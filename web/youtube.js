export function parseYouTubeURL(value) {
  let u; try { u = new URL(value.trim()); } catch { throw new Error('正しいYouTubeリンクを入力してください。'); }
  let id; const parts=u.pathname.split('/');
  if(['http:','https:'].includes(u.protocol)) {
    if(u.hostname==='youtu.be') id=parts[1];
    else if(['youtube.com','www.youtube.com','m.youtube.com','music.youtube.com'].includes(u.hostname)) id=u.pathname==='/watch'?u.searchParams.get('v'):['shorts','embed','live'].includes(parts[1])?parts[2]:null;
  }
  if(!/^[A-Za-z0-9_-]{11}$/.test(id||'')) throw new Error('動画のYouTubeリンクを入力してください。');
  return id;
}
