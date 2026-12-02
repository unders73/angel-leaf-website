(() => {
  const trigger = document.querySelector('.view-inside');
  const dialog = document.getElementById('book-video');
  const video = dialog.querySelector('video');
  const status = dialog.querySelector('.video-message');
  const inspector = document.querySelector('.spread-dialog');
  const scroll = inspector.querySelector('.spread-scroll');
  const image = scroll.querySelector('img');
  const inspect = document.getElementById('inspect-spread');
  const zoom = document.getElementById('zoom-spread');
  const spreads = [6, 8, 10];
  let selected = 0;

  function message(text) {
    status.textContent = text;
    status.hidden = !text;
  }
  trigger.addEventListener('click', () => {
    message('');
    dialog.showModal();
    video.poster = video.dataset.poster;
    video.src = video.dataset.src;
    if (!matchMedia('(prefers-reduced-motion: reduce)').matches) {
      video.play().catch(() => {
        if (dialog.open && !video.error) message('Press Play to start the preview.');
      });
    }
  });
  video.addEventListener('playing', () => message(''));
  video.addEventListener('error', () => message('The video could not be loaded. Select Inspect spread to see the pages.'));
  document.getElementById('close-preview').addEventListener('click', () => dialog.close());
  dialog.addEventListener('close', () => {
    video.pause();
    video.removeAttribute('src');
    video.removeAttribute('poster');
    video.load();
    trigger.focus({preventScroll:true});
  });

  function setZoom(value) {
    scroll.classList.toggle('zoomed', value);
    zoom.setAttribute('aria-pressed', String(value));
    zoom.textContent = value ? 'Fit spread' : 'Zoom in';
    scroll.scrollTo(0, 0);
  }
  function showSpread(index) {
    selected = index;
    const page = spreads[index];
    const caption = 'Pages ' + page + '–' + (page + 1);
    image.src = (inspector.dataset.spreadDir || 'media/') + 'spread-' + page + '.jpg';
    image.alt = (inspector.dataset.bookTitle || 'Journeys of Yesterday') + ', ' + caption.toLowerCase();
    document.getElementById('spread-title').textContent = caption;
    document.getElementById('prev-spread').disabled = index === 0;
    document.getElementById('next-spread').disabled = index === spreads.length - 1;
    setZoom(false);
  }
  inspect.addEventListener('click', () => {
    video.pause();
    showSpread(video.currentTime < 8.45 ? 0 : video.currentTime < 12.95 ? 1 : 2);
    inspector.showModal();
  });
  document.getElementById('prev-spread').addEventListener('click', () => showSpread(selected - 1));
  document.getElementById('next-spread').addEventListener('click', () => showSpread(selected + 1));
  zoom.addEventListener('click', () => setZoom(!scroll.classList.contains('zoomed')));
  document.getElementById('close-spread').addEventListener('click', () => inspector.close());
  inspector.addEventListener('close', () => inspect.focus());
})();
