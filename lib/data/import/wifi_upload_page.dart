const wifiUploadPage = r'''<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <title>Fbooks</title>
  <style>
    :root {
      color-scheme: light dark;
      font-family: Inter, system-ui, sans-serif;
      background: #f5f4ef;
      color: #20231f;
    }
    body { max-width: 580px; margin: 10vh auto; padding: 24px; }
    h1 { font-size: 28px; }
    label { display: block; margin: 24px 0 8px; }
    input, button {
      font: inherit;
      padding: 12px;
      border: 1px solid #858b80;
      border-radius: 8px;
      box-sizing: border-box;
    }
    input { width: 100%; background: transparent; color: inherit; }
    button {
      cursor: pointer;
      background: #526557;
      color: white;
      margin: 20px 8px 0 0;
    }
    button:disabled { opacity: .5; cursor: default; }
    progress { width: 100%; margin-top: 24px; }
    #status { white-space: pre-wrap; overflow-wrap: anywhere; line-height: 1.6; }
    @media (prefers-color-scheme: dark) {
      :root { background: #232624; color: #eee; }
      button { background: #647c6a; }
    }
  </style>
</head>
<body>
  <h1 id="title"></h1>
  <p id="help"></p>
  <label for="code" id="code-label"></label>
  <input id="code" inputmode="numeric" maxlength="8" autocomplete="off">
  <label for="files" id="files-label"></label>
  <input id="files" type="file" multiple accept=".mp3,.m4a,.m4b,.cbz,.epub,.pdf,.txt,.mobi,.azw3,.fb2,.fbz,.fb2.zip">
  <button id="send"></button>
  <button id="cancel" disabled></button>
  <progress id="progress" max="1" value="0" hidden></progress>
  <p id="status" role="status"></p>
  <script>
    const chinese = navigator.language.toLowerCase().startsWith('zh');
    const words = chinese ? {
      title: 'Wi-Fi 传书',
      help: '输入阅读器显示的连接口令。每个文件最大 2 GiB，请保持阅读器运行。',
      code: '连接口令', files: '选择书籍', send: '上传', cancel: '取消',
      queued: '已进入阅读器待导入队列',
      cancelled: '已取消，已上传的文件保留在队列中。',
      invalid: '请输入八位连接口令并选择书籍。',
      codeError: '连接口令不正确。',
      rate: '口令尝试过多，请一分钟后重试。',
      busy: '阅读器正在接收另一份文件，请稍后重试。',
      format: '文件格式不支持。', size: '文件超过 2 GiB。',
      failed: '上传失败，请检查阅读器和网络后重试。'
    } : {
      title: 'Wi-Fi transfer',
      help: 'Enter the connection code shown in Fbooks. Maximum 2 GiB per file. Keep Fbooks running.',
      code: 'Connection code', files: 'Choose books', send: 'Upload', cancel: 'Cancel',
      queued: 'Added to the reader import queue',
      cancelled: 'Cancelled. Uploaded files remain in the import queue.',
      invalid: 'Enter the eight-digit code and choose books.',
      codeError: 'Incorrect connection code.',
      rate: 'Too many code attempts. Retry in one minute.',
      busy: 'Another upload is active. Retry shortly.',
      format: 'Unsupported book format.', size: 'File exceeds 2 GiB.',
      failed: 'Upload failed. Check Fbooks and the network, then retry.'
    };
    document.documentElement.lang = chinese ? 'zh' : 'en';
    const get = id => document.getElementById(id);
    const labels = {
      title: 'title', help: 'help', 'code-label': 'code',
      'files-label': 'files', send: 'send', cancel: 'cancel'
    };
    for (const [id, key] of Object.entries(labels)) {
      get(id).textContent = words[key];
    }
    let activeRequest = null;
    let cancelled = false;

    function setBusy(busy) {
      get('send').disabled = busy;
      get('files').disabled = busy;
      get('code').disabled = busy;
      get('cancel').disabled = !busy;
    }

    function uploadFile(file, code) {
      get('progress').value = 0;
      return new Promise((resolve, reject) => {
        const request = activeRequest = new XMLHttpRequest();
        request.open('POST', '/upload?name=' + encodeURIComponent(file.name));
        request.setRequestHeader('X-Fbooks-Code', code);
        request.setRequestHeader('Content-Type', 'application/octet-stream');
        request.upload.onprogress = event => {
          if (event.lengthComputable && event.total > 0) {
            get('progress').value = event.loaded / event.total;
          }
        };
        request.onload = () => {
          if (request.status === 202) {
            get('status').textContent += file.name + ' — ' + words.queued + '\n';
            resolve();
          } else {
            const errors = {
              401: words.codeError, 429: words.rate, 409: words.busy,
              415: words.format, 413: words.size
            };
            reject(Error(errors[request.status] || words.failed));
          }
        };
        request.onerror = () => reject(Error(words.failed));
        request.onabort = () => reject(Error(words.cancelled));
        request.send(file);
      });
    }

    get('cancel').onclick = () => {
      cancelled = true;
      if (activeRequest) activeRequest.abort();
    };
    get('send').onclick = async () => {
      const files = [...get('files').files];
      const code = get('code').value.trim();
      if (!/^\d{8}$/.test(code) || !files.length) {
        get('status').textContent = words.invalid;
        return;
      }
      cancelled = false;
      setBusy(true);
      get('progress').hidden = false;
      get('progress').value = 0;
      get('status').textContent = '';
      try {
        for (const file of files) {
          if (cancelled) break;
          if (file.size > 2147483648) throw Error(words.size);
          await uploadFile(file, code);
        }
      } catch (error) {
        get('status').textContent += error.message;
      } finally {
        activeRequest = null;
        setBusy(false);
      }
    };
  </script>
</body>
</html>''';
