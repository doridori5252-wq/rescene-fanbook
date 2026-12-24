// 구글 플레이 공식 별점 창. 실제로 띄울지는 구글이 정한다.
exports.ask = function () {
  return new Promise(function (ok, no) { cordova.exec(ok, no, 'PlayReview', 'ask', []); });
};
