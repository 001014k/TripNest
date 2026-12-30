import test from 'node:test';
import assert from 'node:assert/strict';
import { convertRow, isReference, withoutGoogleValues } from './convert.mjs';

const place = { id: 'ChIJabc', name: '서울 카페', address: '대한민국 서울특별시 성동구 테스트로 1' };

test('Google 이름과 주소가 같으면 둘 다 장소 ID로 바꾼다', () => {
  assert.deepEqual(convertRow({ title: '서울카페', address: '서울특별시 성동구 테스트로 1' }, place),
    { title: 'google-place:ChIJabc', address: 'google-place:ChIJabc' });
});
test('사용자가 고친 이름은 지킨다', () => {
  assert.equal(convertRow({ title: '우리 아지트', address: place.address }, place).title, '우리 아지트');
});
test('주소가 다르거나 비어 있으면 바꾸지 않는다', () => {
  assert.equal(convertRow({ title: '서울 카페', address: '부산 1' }, place), null);
  assert.equal(convertRow({ title: '서울 카페', address: '' }, place), null);
  assert.equal(convertRow({ title: '서울 카페', address: place.address }, null), null);
});
test('장소 ID 표기를 구분하고 추천 기록에서 별점·좌표만 뺀다', () => {
  assert.ok(isReference('google-address:abc'));
  assert.ok(!isReference('서울'));
  assert.deepEqual(withoutGoogleValues([{ title: 'a', rating: 4, lat: 1, lng: 2, placeId: 'p' }]), [{ title: 'a', placeId: 'p' }]);
  assert.deepEqual(withoutGoogleValues(null), []);
});
