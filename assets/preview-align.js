// The supplied K-pop textures are opaque to all four edges. Measure the
// aspect-fitted sheet and its rotation, rather than the gallery row.
(() => {
  const button = document.querySelector('.view-inside');
  const gallery = document.querySelector('.gallery');
  const tip = document.querySelector('.gallery-tip');
  const context = document.createElement('canvas').getContext('2d');
  function align() {
    const bottoms = [];
    gallery.querySelectorAll('.art-button').forEach(card => {
      const image = card.querySelector('img');
      if (!card.getClientRects().length || !image.naturalWidth) return;
      const fit = Math.min(image.clientWidth / image.naturalWidth, image.clientHeight / image.naturalHeight);
      const transform = new DOMMatrix(getComputedStyle(card).transform === 'none' ? undefined : getComputedStyle(card).transform);
      const rect = card.getBoundingClientRect();
      const sheetHeight = fit * (Math.abs(transform.b) * image.naturalWidth + Math.abs(transform.d) * image.naturalHeight);
      bottoms.push(rect.top + (rect.height + sheetHeight) / 2);
    });
    if (!bottoms.length) return;
    const range = document.createRange();
    range.selectNodeContents(tip.firstChild);
    const text = range.getBoundingClientRect();
    const style = getComputedStyle(tip);
    context.font = style.fontWeight + ' ' + style.fontSize + ' ' + style.fontFamily;
    const ink = context.measureText(tip.firstChild.textContent);
    const top = text.top + (text.height - ink.fontBoundingBoxAscent - ink.fontBoundingBoxDescent) / 2
      + ink.fontBoundingBoxAscent - ink.actualBoundingBoxAscent;
    const row = button.parentElement.getBoundingClientRect();
    const offset = (Math.max(...bottoms) + top - row.top - row.bottom) / 2;
    button.style.transform = 'translateY(' + offset + 'px)';
  }
  new ResizeObserver(align).observe(gallery);
  gallery.querySelectorAll('img').forEach(image => image.addEventListener('load', align));
  gallery.addEventListener('transitionend', align);
  document.fonts.ready.then(align);
  window.addEventListener('resize', align);
})();
