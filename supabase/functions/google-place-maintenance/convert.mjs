// 예전에 글자로 저장한 이름·주소를 장소 ID 표기로 바꿀지 정합니다.
const norm = (value) => String(value ?? '').toLowerCase().replace(/^대한민국\s*/, '').replace(/[\s,]+/g, '');
export const isReference = (value) => /^google-(place|address):/.test(String(value ?? ''));

/**
 * 주소가 Google의 현재 주소와 같을 때만 같은 장소로 봅니다.
 * 이름은 Google 이름과 같을 때만 바꾸고, 사용자가 고친 이름은 그대로 둡니다.
 * 확신할 수 없으면 null을 돌려주고 아무것도 바꾸지 않습니다.
 */
export function convertRow(row, place) {
  if (!place?.id || !norm(row.address) || norm(row.address) !== norm(place.address)) return null;
  const reference = `google-place:${place.id}`;
  return { title: norm(row.title) === norm(place.name) ? reference : row.title, address: reference };
}

export function withoutGoogleValues(places) {
  return (Array.isArray(places) ? places : []).map((place) => {
    const { rating: _rating, lat: _lat, lng: _lng, ...rest } = place ?? {};
    return rest;
  });
}
