const copyButton = document.querySelector('.copy-button');
const sourceUrl = document.querySelector('#source-url');
const copyStatus = document.querySelector('.copy-status');

copyButton.addEventListener('click', async () => {
  if (navigator.clipboard?.writeText) {
    try {
      await navigator.clipboard.writeText(sourceUrl.textContent.trim());
      copyStatus.textContent = '已复制源地址。';
      return;
    } catch {
      // Leave the address available for manual copying if access is denied.
    }
  }

  const selection = window.getSelection();
  if (selection) {
    const range = document.createRange();
    range.selectNodeContents(sourceUrl);
    selection.removeAllRanges();
    selection.addRange(range);
  }
  copyStatus.textContent = '请长按或选中地址，再使用系统复制命令。';
});

copyButton.hidden = false;
