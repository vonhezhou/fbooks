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
  <button id="skip" hidden></button>
  <p id="batch-progress"></p>
  <ul id="tasks"></ul>
  <progress id="progress" max="1" value="0" hidden></progress>
  <p id="status" role="status"></p>
  <script>
    const chinese = navigator.language.toLowerCase().startsWith('zh');
    const words = chinese ? {
      title: 'Wi-Fi 传书',
      help: '传输未加密，请在可信局域网使用。支持多选，每本上传并导入完成后继续下一本。请保持 Fbooks 在前台。',
      code: '连接口令', files: '选择书籍', send: '上传／继续', cancel: '结束本批次', skip: '跳过当前书籍',
      invalid: '请输入八位连接口令并选择书籍。',
      codeError: '口令不正确或接收已重新开启，请核对 App。',
      rate: '口令尝试过多，请一分钟后重试。', busy: '另一个批次正在处理，请先完成或结束它。',
      format: '文件格式不支持或文件超过 2 GiB。',
      failed: '传输或导入失败，已完成的书籍保留。可重试当前书籍，或跳过后继续。',
      network: '无法连接 Fbooks。请检查网络与接收状态，再继续。',
      space: '设备空间不足。请释放空间后重试。',
      storage: '无法检查设备可用空间，已暂停接收。请检查 App 后重试。',
      cancelled: '本批次已结束。已接收的书籍继续导入。',
      states: {waiting:'等待上传', transferring:'上传中', waitingImport:'等待导入', importing:'导入中',
        completed:'已加入书库', duplicate:'书库已存在', failed:'失败', cancelled:'已取消', skipped:'已跳过'}
    } : {
      title: 'Wi-Fi transfer',
      help: 'Unencrypted transfer: use a trusted network. Select multiple books; each is uploaded and imported before the next. Keep Fbooks in the foreground.',
      code: 'Connection code', files: 'Choose books', send: 'Upload / continue', cancel: 'End batch', skip: 'Skip current book',
      invalid: 'Enter the eight-digit code and choose books.',
      codeError: 'Incorrect or expired code. Check Fbooks.', rate: 'Too many attempts. Retry in one minute.',
      busy: 'Another batch is pending. Complete or end it first.', format: 'Unsupported format or file exceeds 2 GiB.',
      failed: 'Transfer or import failed. Completed books are kept. Retry this book or skip it to continue.',
      network: 'Cannot connect to Fbooks. Check the network and receiver, then continue.',
      space: 'Not enough device storage. Free space and retry.',
      storage: 'Cannot check device storage. Check Fbooks and retry.',
      cancelled: 'Batch ended. Received books will still be imported.',
      states: {waiting:'Waiting to upload', transferring:'Uploading', waitingImport:'Waiting to import', importing:'Importing',
        completed:'Added to library', duplicate:'Already in library', failed:'Failed', cancelled:'Cancelled', skipped:'Skipped'}
    };
    document.documentElement.lang = chinese ? 'zh' : 'en';
    const get = id => document.getElementById(id);
    for (const [id, key] of Object.entries({title:'title', help:'help', 'code-label':'code',
      'files-label':'files', send:'send', cancel:'cancel', skip:'skip'})) get(id).textContent = words[key];
    let activeRequest = null;
    let stopped = false;
    let batch = null;
    let code = '';
    let next = 0;
    let busy = false;
    let generation = 0;
    let registration = null;
    function setBusy(value) {
      busy = value;
      get('send').disabled = value;
      get('files').disabled = value || batch !== null;
      get('code').disabled = value;
      get('cancel').disabled = batch === null;
      get('skip').hidden = true;
    }
    async function api(path, body) {
      const response = await fetch(path, {
        method: body === undefined ? 'GET' : 'POST',
        headers: {'X-Fbooks-Code':code, ...(body === undefined ? {} : {'Content-Type':'application/json'})},
        body: body === undefined ? undefined : JSON.stringify(body), cache:'no-store'
      });
      if (!response.ok) {
        const errors = {400:words.format, 401:words.codeError, 429:words.rate, 409:words.busy, 503:words.storage, 507:words.space};
        throw Error(errors[response.status] || words.failed);
      }
      return response.json();
    }
    function render(tasks) {
      get('tasks').replaceChildren(...batch.ids.map((id, i) => {
        const task = tasks.find(t => t.id === id);
        const row = document.createElement('li');
        const state = task ? words.states[task.stage] : words.network;
        row.textContent = batch.files[i].name + ' — ' + state;
        return row;
      }));
      const finished = batch.ids.filter(id => tasks.some(t => t.id === id && ['completed','duplicate','skipped'].includes(t.stage))).length;
      get('batch-progress').textContent = finished + ' / ' + batch.ids.length;
    }
    function uploadFile(file, id) {
      get('progress').hidden = false;
      get('progress').value = 0;
      return new Promise((resolve, reject) => {
        const request = activeRequest = new XMLHttpRequest();
        request.open('POST', '/upload?name=' + encodeURIComponent(file.name) + '&task=' + encodeURIComponent(id));
        request.setRequestHeader('X-Fbooks-Code', code);
        request.setRequestHeader('Content-Type', 'application/octet-stream');
        request.upload.onprogress = event => {
          if (event.lengthComputable && event.total > 0) get('progress').value = event.loaded / event.total;
        };
        request.onload = () => {
          if (request.status === 202) resolve();
          else reject(Error(({401:words.codeError, 429:words.rate, 409:words.busy, 415:words.format,
            413:words.format, 503:words.storage, 507:words.space})[request.status] || words.failed));
        };
        request.onerror = () => reject(Error(words.network));
        request.onabort = () => reject(Error(words.cancelled));
        request.send(file);
      });
    }
    async function continueBatch() {
      if (busy) return;
      const files = batch ? batch.files : [...get('files').files];
      code = get('code').value.trim();
      if (!/^\d{8}$/.test(code) || !files.length) { get('status').textContent = words.invalid; return; }
      const run = ++generation;
      stopped = false;
      setBusy(true);
      get('status').textContent = '';
      try {
        if (!batch) {
          registration ??= {clientId:Array.from(crypto.getRandomValues(new Uint8Array(16)), x => x.toString(16).padStart(2,'0')).join(''),
            files:files.map(f => ({name:f.name,size:f.size}))};
          const registered = await api('/batch', registration);
          if (run !== generation) return;
          batch = {...registered, files}; next = 0;
          get('cancel').disabled = false;
          get('files').disabled = true;
        }
        while (next < batch.ids.length && !stopped) {
          const id = batch.ids[next];
          let snapshot = (await api('/tasks')).tasks;
          if (run !== generation) return;
          render(snapshot);
          let task = snapshot.find(t => t.id === id);
          if (!task) throw Error(words.network);
          if (task.stage === 'failed') {
            await api('/retry?id=' + encodeURIComponent(id), {});
            task = (await api('/tasks')).tasks.find(t => t.id === id);
          }
          if (stopped || run !== generation) break;
          if (task.stage === 'waiting') await uploadFile(batch.files[next], id);
          while (!stopped) {
            snapshot = (await api('/tasks')).tasks;
            if (run !== generation) return;
            render(snapshot);
            task = snapshot.find(t => t.id === id);
            if (!task) throw Error(words.network);
            if (['completed','duplicate','skipped'].includes(task.stage)) break;
            if (['failed','cancelled'].includes(task.stage)) throw Error(task.error === 'space' ? words.space : task.error === 'storage' ? words.storage : words.failed);
            await new Promise(resolve => setTimeout(resolve, 500));
          }
          if (!stopped) next++;
        }
        if (!stopped && next === batch.ids.length) {
          batch = null; registration = null;
        }
      } catch (error) {
        if (run === generation) get('status').textContent = error.message;
      } finally {
        if (run !== generation) return;
        activeRequest = null;
        get('progress').hidden = true;
        setBusy(false);
        get('skip').hidden = !batch || stopped;
      }
    }
    get('files').onchange = () => { registration = null; };
    get('send').onclick = continueBatch;
    get('cancel').onclick = async () => {
      ++generation;
      stopped = true;
      if (activeRequest) activeRequest.abort();
      try { await api('/cancel', {}); batch = null; registration = null; }
      catch (error) { get('status').textContent = error.message; return; }
      get('status').textContent = words.cancelled;
      setBusy(false);
    };
    get('skip').onclick = async () => {
      if (!batch || busy) return;
      const run = generation;
      setBusy(true);
      try {
        await api('/skip?id=' + encodeURIComponent(batch.ids[next]), {});
        if (run !== generation) return;
        next++;
        setBusy(false);
        await continueBatch();
      } catch (error) {
        if (run === generation) { get('status').textContent = error.message; setBusy(false); get('skip').hidden = false; }
      }
    };
  </script>
</body>
</html>''';
