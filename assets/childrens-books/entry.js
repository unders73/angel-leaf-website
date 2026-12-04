if (location.hash === '#view-inside') {
  document.querySelector('.view-inside').click();
  history.replaceState(null, '', location.pathname + location.search);
}
