import { createClient } from 'npm:@supabase/supabase-js@2';
import { convertRow, isReference, withoutGoogleValues } from './convert.mjs';

// mode "refresh": 오래된 좌표를 새로 받습니다. 예약 작업이 부릅니다.
// mode "convert": 예전에 글자로 저장한 장소를 장소 ID로 바꿉니다. apply가 true일 때만 저장합니다.
const places = 'https://places.googleapis.com/v1/places';
const tables = [
  { name: 'user_markers', title: 'title', address: 'address' },
  { name: 'travel_posts', title: 'place_title', address: 'place_address' },
  { name: 'shared_links', title: 'place_title', address: 'place_address' },
];

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') return new Response('Method not allowed', { status: 405 });
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  // 앱이 아니라 관리자와 예약 작업만 부를 수 있습니다.
  if (!serviceKey || req.headers.get('Authorization') !== `Bearer ${serviceKey}`) {
    return new Response('Unauthorized', { status: 401 });
  }
  const key = Deno.env.get('GOOGLE_MAPS_SERVER_KEY');
  if (!key) return Response.json({ error: 'Maps key not configured' }, { status: 503 });
  const db = createClient(Deno.env.get('SUPABASE_URL')!, serviceKey,
    { auth: { persistSession: false, autoRefreshToken: false } });
  const body = await req.json().catch(() => ({}));

  const google = (path: string, fields: string, init: RequestInit = {}) =>
    fetch(`${places}${path}`, { ...init, signal: AbortSignal.timeout(10000),
      headers: { 'Content-Type': 'application/json', 'X-Goog-Api-Key': key, 'X-Goog-FieldMask': fields } });

  if (body.mode === 'refresh') {
    const { data, error } = await db.rpc('stale_google_places', { p_limit: 200 });
    if (error) return Response.json({ error: 'Queue unavailable' }, { status: 500 });
    const result = { refreshed: 0, removed: 0, failed: 0 };
    for (const { place_id: id } of data ?? []) {
      try {
        const response = await google(`/${encodeURIComponent(id)}?languageCode=ko`, 'location');
        // 일시적인 오류로 좌표를 지우지 않도록, Google이 없다고 답한 장소만 비웁니다.
        const gone = response.status === 404;
        if (!response.ok && !gone) throw new Error(`HTTP ${response.status}`);
        const location = gone ? null : (await response.json()).location;
        if (!gone && (typeof location?.latitude !== 'number' || typeof location?.longitude !== 'number')) {
          throw new Error('No location');
        }
        const { error: saveError } = await db.rpc('set_google_place_position',
          { p_place_id: id, p_lat: location?.latitude ?? null, p_lng: location?.longitude ?? null });
        if (saveError) throw new Error('Save failed');
        if (gone) result.removed++; else result.refreshed++;
      } catch {
        result.failed++;
      }
    }
    return Response.json(result);
  }

  if (body.mode === 'convert') {
    const apply = body.apply === true;
    const result: Record<string, unknown> = { apply };
    for (const table of tables) {
      const { data, error } = await db.from(table.name).select(
        `id, ${table.title}, ${table.address}${table.name === 'user_markers' ? ', snippet' : ''}`);
      if (error) return Response.json({ error: `${table.name} unavailable` }, { status: 500 });
      const count = { converted: 0, keptName: 0, unmatched: 0, failed: 0 };
      for (const raw of (data ?? []) as unknown as Record<string, string>[]) {
        const row = { title: raw[table.title], address: raw[table.address] };
        if (!row.address?.trim() || isReference(row.address)) continue;
        try {
          const search = await google(':searchText', 'places.id', { method: 'POST',
            body: JSON.stringify({ textQuery: `${row.title ?? ''} ${row.address}`, maxResultCount: 1, languageCode: 'ko', regionCode: 'KR' }) });
          if (!search.ok) throw new Error(`HTTP ${search.status}`);
          const id = (await search.json()).places?.[0]?.id;
          let place = null;
          if (id) {
            const response = await google(`/${encodeURIComponent(id)}?languageCode=ko`, 'displayName,formattedAddress');
            if (!response.ok) throw new Error(`HTTP ${response.status}`);
            const found = await response.json();
            place = { id, name: found.displayName?.text, address: found.formattedAddress };
          }
          const next = convertRow(row, place);
          if (!next) { count.unmatched++; continue; }
          if (apply) {
            // 예전 좌표는 받은 날짜를 알 수 없으므로 다음 refresh에서 바로 새로 받게 합니다.
            const values: Record<string, string> = { [table.title]: next.title, [table.address]: next.address,
              coords_at: new Date(0).toISOString() };
            if (table.name === 'travel_posts') {
              values.destination = next.address;
              if (isReference(next.title)) values.title = '공유된 장소';
            }
            if (raw.snippet && raw.snippet === row.address) values.snippet = next.address;
            const { error: saveError } = await db.from(table.name).update(values).eq('id', raw.id);
            if (saveError) throw new Error('Save failed');
            if (table.name === 'user_markers') {
              const { error: copyError } = await db.from('list_bookmarks')
                .update({ snippet: next.address }).eq('marker_id', raw.id).eq('snippet', row.address);
              if (copyError) throw new Error('Copy failed');
            }
          }
          count.converted++;
          if (!isReference(next.title)) count.keptName++;
        } catch {
          count.failed++;
        }
      }
      result[table.name] = count;
    }

    // AI 추천 기록에 남은 별점·좌표를 뺍니다.
    const { data: trips, error: tripError } = await db.from('ai_recommendations').select('id, recommendation_data, conversation');
    if (tripError) return Response.json({ error: 'ai_recommendations unavailable' }, { status: 500 });
    let cleaned = 0;
    for (const trip of trips ?? []) {
      const next = { recommendation_data: withoutGoogleValues(trip.recommendation_data),
        conversation: (Array.isArray(trip.conversation) ? trip.conversation : [])
          .map((m: Record<string, unknown>) => ({ ...m, places: withoutGoogleValues(m.places) })) };
      if (apply) {
        const { error } = await db.from('ai_recommendations').update(next).eq('id', trip.id);
        if (error) continue;
      }
      cleaned++;
    }
    result.ai_recommendations = { cleaned };
    return Response.json(result);
  }
  return Response.json({ error: 'Unknown mode' }, { status: 400 });
});
