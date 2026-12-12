document.addEventListener('submit', () => {
  const button = document.querySelector('button[type="submit"]');
  if (button) {
    button.disabled = true;
    button.textContent = 'Adding...';
  }
});
