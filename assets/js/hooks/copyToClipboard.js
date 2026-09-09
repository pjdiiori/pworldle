const REVERT_DELAY_MS = 2000;

const CopyToClipboard = {
  mounted() {
    const text = this.el.innerText;
    const icon = document.getElementById(`${this.el.id}-clipboard-icon`);
    const message = document.getElementById(`${this.el.id}-copied-message`);

    this.el.addEventListener('click', () => {
      navigator.clipboard.writeText(text);

      icon.classList.remove('hero-clipboard-document-list');
      icon.classList.add('hero-clipboard-document-check', 'text-secondary');

      message.classList.remove('opacity-0', 'scale-95');
      message.classList.add('opacity-100', 'scale-100');

      clearTimeout(this.revertTimeout);
      this.revertTimeout = setTimeout(() => {
        icon.classList.remove('hero-clipboard-document-check', 'text-secondary');
        icon.classList.add('hero-clipboard-document-list');

        message.classList.remove('opacity-100', 'scale-100');
        message.classList.add('opacity-0', 'scale-95');
      }, REVERT_DELAY_MS);
    })
  },

  destroyed() {
    clearTimeout(this.revertTimeout);
  },
};

export default CopyToClipboard;
