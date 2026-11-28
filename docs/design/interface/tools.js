(() => {
  const views = window.FMViews ||= {};
  const esc = value => FM.esc(String(value));
  const icon = (name, size = 16) => FM.icon(name, size);
  const btn = (text, action, style = "", disabled = false) =>
    `<button type="button" class="xt-btn ${style}" data-do="${action}" ${disabled ? "disabled" : ""}>${text}</button>`;
  const link = (text, action) => `<button class="xt-link" type="button" data-do="${action}">${text}</button>`;
  const select = (name, options, current, label, disabled = false) =>
    `<select aria-label="${esc(label)}" data-field="${name}" ${disabled ? "disabled" : ""}>${options.map(([id,title]) => `<option value="${esc(id)}" ${current === id ? "selected" : ""}>${esc(title)}</option>`).join("")}</select>`;
  const field = (name, label, value, type = "text") =>
    `<label class="xt-field"><span>${label}</span><input data-field="${name}" type="${type}" value="${esc(value)}" autocomplete="off" spellcheck="false"></label>`;

  function shell(host, kind, title) {
    caller=requestedCaller;
    requestedCaller=undefined;
    host.innerHTML = `<div class="xt-stage"><section tabindex="-1" class="xt-window xt-${kind}" aria-label="${title}"></section></div>`;
    const win = host.querySelector(".xt-window");
    win.focus({preventScroll:true});
    return win;
  }
  const titlebar = (title, right = "") => `<header class="xt-titlebar">${FM.traffic()}<span class="xt-system-title">${title}</span><div class="xt-trailing">${right}</div></header>`;
  const heading = (name, title, sub, end = "") => `<div class="xt-head"><span class="xt-headmark">${icon(name,22)}</span><div><h2>${title}</h2><p class="xt-sub">${sub}</p></div>${end ? `<span class="xt-file-count">${end}</span>` : ""}</div>`;
  const footer = (note, actions) => `<footer class="xt-foot"><span class="xt-foot-note">${note}</span>${actions}</footer>`;
  const sheet = (title, contents, bind) => FM.dialog(title, `<div class="xt-sheet">${contents}</div>`, bind);
  function selectable(title, value) {
    sheet(title, `<textarea readonly aria-label="${esc(title)}">${esc(value)}</textarea><p class="xt-sub">按 ⌘C 拷贝选中的示例文本。</p><div class="xt-sheet-actions">${btn("完成","close")}</div>`, box => {
      box.querySelector("textarea").focus();
      box.querySelector("textarea").select();
      box.querySelector("[data-do=close]").onclick = FM.closeDialog;
    });
  }
  let requestedCaller, caller;
  function leave() {
    if (caller) views.openSettings(caller);
    else FM.go("finder");
  }
  function exampleTimer(win, callback, delay) {
    return setTimeout(() => { if (win.isConnected) callback(); }, delay);
  }
  function keys(win, close, enter) {
    win.addEventListener("keydown", event => {
      if (event.isComposing || document.querySelector("dialog[open]")) return;
      if (event.key === "Escape") { event.preventDefault(); close(); }
      if (event.key === "Enter" && enter) enter(event);
    });
  }
  const sampleBodies = ["DSC_1831","DSC_1834","DSC_1838","DSC_1842","DSC_1851","DSC_1859"];
  const ruleTitles = { numbering:"添加编号", replace:"替换文本", delete:"删除文本", prepend:"添加前缀", append:"添加后缀", uppercase:"转为大写", lowercase:"转为小写" };
  function newRule(kind) {
    return {kind, text:kind === "replace" || kind === "delete" ? "DSC_" : "", replacement:"", start:"1", step:"1", width:"2", separator:"-", before:"after", bodyMode:"unified", unified:"海岸手记"};
  }
  function applyRules(original, ordinal, rules) {
    let body = original;
    for (const rule of rules) {
      if (rule.kind === "numbering") {
        if (![rule.start,rule.step,rule.width].every(x=>/^\d{1,20}$/.test(x)) || BigInt(rule.step) < 1n || +rule.width < 1 || +rule.width > 20) throw new Error("检查编号的起始值、步长和位数");
        const number = BigInt(rule.start) + BigInt(ordinal)*BigInt(rule.step);
        if (number > 9223372036854775807n) throw new Error("编号超过允许的范围");
        const digits = String(number).padStart(+rule.width,"0");
        body = rule.bodyMode === "unified" ? rule.unified : body;
        body = body ? (rule.before === "before" ? [digits,body] : [body,digits]).join(rule.separator) : digits;
      } else if (rule.kind === "replace" || rule.kind === "delete") {
        if (!rule.text) throw new Error("请输入要查找的文本");
        body = body.split(rule.text).join(rule.kind === "replace" ? rule.replacement : "");
      } else if (rule.kind === "prepend") body = rule.text + body;
      else if (rule.kind === "append") body += rule.text;
      else if (rule.kind === "uppercase") body = body.toUpperCase();
      else if (rule.kind === "lowercase") body = body.toLowerCase();
    }
    return body;
  }
  function ruleEditor(rule, i) {
    const input = (key, name, type) => field(`${i}-${key}`, name, rule[key], type);
    let form = "";
    if (rule.kind === "numbering") {
      form = `<label class="xt-field"><span>名称主体</span>${select(`${i}-bodyMode`,[["unified","统一名称"],["current","当前名称"]],rule.bodyMode,"名称主体")}</label>
      ${rule.bodyMode === "unified" ? input("unified","统一名称") : ""}
      <div class="xt-fields">${input("start","起始值","number")}${input("step","步长","number")}${input("width","位数","number")}</div>
      <div class="xt-fields"><label class="xt-field"><span>编号位置</span>${select(`${i}-before`,[["before","主体前"],["after","主体后"]],rule.before,"编号位置")}</label>${input("separator","分隔符")}</div>`;
    } else if (["replace","delete"].includes(rule.kind)) form = input("text","查找") + (rule.kind === "replace" ? input("replacement","替换为") : "");
    else if (["prepend","append"].includes(rule.kind)) form = input("text","文本");
    return `<article class="xt-rule"><div class="xt-rule-title"><span class="xt-rule-no">${String(i+1).padStart(2,"0")}</span><strong>${ruleTitles[rule.kind]}</strong><button type="button" data-do="manage-${i}" class="xt-iconbtn" aria-label="管理第 ${i+1} 条规则">···</button></div>${form}</article>`;
  }

  views.rename = function(host) {
    const win = shell(host, "rename", "批量重命名");
    let mode = "rules", order = "ascending", listOrder = order, names = "", selected = 0, phase = "edit", timer, receipt;
    const rules = [newRule("numbering")];
    function rows() {
      if (phase === "undo" || phase === "undone") return receipt.map(r => ({from:r.to,to:r.from,error:"",changed:r.from!==r.to}));
      if (phase === "restored") return receipt.map(r => ({...r, to:r.from, changed:false}));
      if (["done","running"].includes(phase) && receipt) return receipt;
      const originals = order === "ascending" ? sampleBodies : [...sampleBodies].reverse();
      const lines = names.replace(/\r\n?/g,"\n").replace(/\n$/,"").split("\n");
      const result = originals.map((body,i) => {
        let next = "", error = "";
        try {
          if (mode === "list" && lines.length !== originals.length) throw new Error(`需要 ${originals.length} 行名称，当前 ${names ? lines.length : 0} 行`);
          next = mode === "list" ? lines[i] : applyRules(body,i,rules);
          if (!next || next.startsWith(".") || next.endsWith(".") || next !== next.trim() || /[\\/:\u0000-\u001f\u007f]/u.test(next)) throw new Error("名称为空或含无效字符");
          if (new TextEncoder().encode(next+".jpg").length > 255) throw new Error("名称过长");
        } catch (err) { error = err.message; }
        return {from:body+".jpg",to:next ? next+".jpg" : "",error,changed:body!==next};
      });
      for (const r of result) {
        if (!r.error && result.some(other=>other!==r && other.to.normalize("NFD").toLowerCase() === r.to.normalize("NFD").toLowerCase())) r.error="多个项目使用了同一名称";
      }
      return result;
    }
    function renderPreview() {
      const data = rows(), issues = data.filter(r=>r.error), changed = data.filter(r=>r.changed && !r.error).length;
      const firstIssue = issues[0], isUndo = phase === "undo", locked = phase !== "edit" && !isUndo;
      const state = {running:"正在重命名",done:"重命名完成",restored:"已恢复操作前名称",undone:"已撤销重命名",undo:"可以撤销本次重命名"};
      const title = state[phase] || (firstIssue ? "预览有待处理的问题" : changed ? "可以重命名" : "等待名称变化");
      const status = phase === "running" ? "示例批次正在处理中，可以停止并恢复。" :
        firstIssue ? `${firstIssue.error}。` : phase === "restored" ? "本批次的所有项目均已恢复原名。" :
        phase === "undone" ? "示例项目已恢复原始名称。" : `${changed} 项${phase === "done" ? "已更改" : "将更改"} · ${data.length-changed} 项保留原名。扩展名和隐藏状态受保护。`;
      const preview = win.querySelector(".xt-preview");
      const top = preview.scrollTop;
      preview.innerHTML = `<div class="xt-between"><h3>${isUndo ? "撤销预览" : "名称预览"}</h3>${select("order",[["ascending","原名升序"],["descending","原名降序"]],order,"预览排序",phase!=="edit")}</div>
        <div class="xt-notice" ${firstIssue ? "data-warn" : ""} role="status"><div><strong>${title}</strong><p>${esc(status)} ${firstIssue ? link("定位首个问题","issue") : ""}</p></div></div>
        <table class="xt-table"><thead><tr><th scope="col">原名称</th><th scope="col">新名称</th><th scope="col">状态</th></tr></thead><tbody>${data.map((r,i)=>{
          const state = r.error ? "⚠ 冲突或无效" : phase === "done" ? (r.changed ? "✓ 已更改":"— 保留") : ["undone","restored"].includes(phase) ? "✓ 已恢复" : phase === "running" ? "处理中" : r.changed ? "↗ 将更改" : "— 保留";
          return `<tr data-r="${i}" aria-selected="${i===selected}" ${r.error ? "data-warn" : ""}><td><button type="button" class="xt-rowbtn" aria-label="查看 ${esc(r.from)}">${esc(r.from)}</button></td><td><strong>${esc(r.to || "—")}</strong></td><td class="xt-state">${state}</td></tr>`;}).join("")}</tbody></table>
        <div class="xt-selection-info" aria-live="polite">${esc(data[selected].from)} → ${esc(data[selected].to || "待填写")}${data[selected].error ? `<br>${esc(data[selected].error)}` : ""}</div>`;
      preview.scrollTop = top;
      win.querySelector(".xt-foot").outerHTML = footer("",
        phase === "running" ? btn("停止并恢复","stop") :
        phase==="done" ? btn("关闭","close")+btn("撤销上次批量重命名…","undo","xt-primary") :
        locked ? btn("关闭","close","xt-primary") :
        btn("取消","close")+btn(`${isUndo ? "撤销" : "重命名"} ${changed} 个项目`,"commit","xt-primary",!!firstIssue || !changed));
    }
    function render() {
      const locked = phase !== "edit";
      win.innerHTML = titlebar("文件工具") + heading("pencil","批量重命名","海岸影集",`${sampleBodies.length} 个项目`) +
        `<div class="xt-split"><aside class="xt-inspect"><fieldset class="xt-imageset" ${locked ? "disabled":""}><legend>命名方式</legend><div class="xt-segments">${["rules","list"].map((v,i)=>`<button type="button" data-do="mode-${v}" aria-pressed="${mode === v}">${["规则","名称列表"][i]}</button>`).join("")}</div>
        ${mode==="rules" ? rules.map((r,i)=>ruleEditor(r,i)).join("") + btn("＋ 添加规则","add","xt-rule-action",rules.length>=32) :
          `<label class="xt-field"><span>每行一个名称，共 ${sampleBodies.length} 行</span><textarea class="xt-names" data-field="names" spellcheck="false" placeholder="海岸手记-01&#10;海岸手记-02">${esc(names)}</textarea></label><p class="xt-sub">只填写名称主体，扩展名会自动保留。</p>${link("填入原名称","fill")}`}
        </fieldset></aside><div class="xt-preview"></div></div>`+footer("","");
      renderPreview();
    }
    function reassign(apply) {
      sheet("重新分配名称？",`<p>名称列表将按新的排序重新匹配 ${sampleBodies.length} 个项目。</p><div class="xt-sheet-actions">${btn("取消","cancel")}${btn("重新分配","apply")}</div>`,box=>{
        box.querySelector("[data-do=cancel]").focus();
        box.querySelector("[data-do=cancel]").onclick=FM.closeDialog;
        box.querySelector("[data-do=apply]").onclick=()=>{FM.closeDialog();apply();render();};
      });
    }
    function commit() {
      const data=rows();
      if (data.some(r=>r.error) || !data.some(r=>r.changed) || !["edit","undo"].includes(phase)) return;
      if (phase==="undo") {phase="undone";render();return;}
      receipt=data;phase="running";render();
      timer=exampleTimer(win,()=>{phase="done";render();},900);
    }
    function stopOrClose() {
      if (phase==="running") {clearTimeout(timer);phase="restored";render();} else leave();
    }
    render();
    keys(win,stopOrClose,event=>{if(event.metaKey){event.preventDefault();commit();}});
    win.addEventListener("click", e => {
      const row=e.target.closest("[data-r]"), action=e.target.closest("[data-do]")?.dataset.do;
      if (row) { selected=+row.dataset.r; renderPreview(); win.querySelectorAll(".xt-rowbtn")[selected].focus({preventScroll:true}); return; }
      if (!action) return;
      if (action==="close" || action==="stop") return stopOrClose();
      if (action==="commit") return commit();
      if (action==="undo") {phase="undo";render();return;}
      if (action==="issue") {selected=rows().findIndex(r=>r.error);renderPreview();win.querySelectorAll(".xt-rowbtn")[selected].focus();return;}
      if (phase!=="edit") return;
      if (action.startsWith("mode-")) {
        const next=action.slice(5);
        if (next==="list" && names && listOrder!==order) {reassign(()=>{mode=next;listOrder=order;});return;}
        mode=next;
      } else if (action==="fill") {names=(order==="ascending" ? sampleBodies : [...sampleBodies].reverse()).join("\n");listOrder=order;}
      else if (action==="add") {
        sheet("添加规则",`<div class="xt-tool-list">${Object.entries(ruleTitles).map(([k,v])=>btn(v,k,"xt-choice")).join("")}</div>`, box=>{
          box.querySelector(".xt-tool-list").onclick=event=>{const k=event.target.closest("[data-do]")?.dataset.do;if(k in ruleTitles){rules.push(newRule(k));FM.closeDialog();render();win.querySelector(".xt-inspect").scrollTop=10000;}};
        });return;
      } else if (action.startsWith("manage-")) {
        const i=+action.slice(7);
        sheet(ruleTitles[rules[i].kind],`<div class="xt-rule-actions">${btn("向上移动","up","",i===0)}${btn("向下移动","down","",i===rules.length-1)}${btn("移除规则","remove")}</div>`,box=>{
          box.querySelector(".xt-rule-actions").onclick=event=>{const k=event.target.closest("button")?.dataset.do;if(!k)return;const [rule]=rules.splice(i,1);if(k!=="remove") rules.splice(k==="up"?i-1:i+1,0,rule);FM.closeDialog();render();};
        });return;
      } else return;
      render();
    });
    win.addEventListener("input", e=>{
      const {field}=e.target.dataset;
      if (!field || e.target.matches("select") || phase!=="edit") return;
      if (field==="names") {names=e.target.value;listOrder=order;}
      else {const [i,key]=field.split("-");rules[+i][key]=e.target.value;}
      renderPreview();
    });
    win.addEventListener("change", e=>{
      const {field}=e.target.dataset;
      if (!field || !e.target.matches("select") || phase!=="edit") return;
      const next=e.target.value;
      if (field==="order") {
        if (mode==="list" && names && next!==order) {e.target.value=order;reassign(()=>{order=next;listOrder=next;});return;}
        order=next;
      } else {const [i,key]=field.split("-");rules[+i][key]=next;}
      render();
    });
    host.addEventListener("fmleave",()=>clearTimeout(timer),{once:true});
  };

  // Hex values for the sixty UTF-8 bytes of the sample field note.
  const digests = {
    "MD5":"09ba3fea2bbe1c70ea8aec7730ebbb91",
    "SHA-1":"bb7c1b1b3a5005ef6af8de4cd11f368d7bcd26e8",
    "SHA-256":"43ff0818e9c97eb3fb39831f848a5c19f7f5583628f58aa93436b43e9ac2d83d",
    "SHA-512":"b9d632794cfada2a5272b0793dba0cff5c310af48a8ad1e430a2cf2756ff3224b1d72d98bf7a58838fe38e07a190fbc58767ecd2fa25c1e1612a771ed31a8f37"
  };
  views.info = function(host) {
    const win=shell(host,"info","文件信息");
    const path="/示例/海岸影集/勘景记录.txt";
    let algorithm="SHA-256", phase="idle", timer, expected="", comparisonOpen=false, pathOpen=false;
    const all=()=>algorithm==="all";
    function compare() {
      const value=expected.trim();
      if (all()) return "请选择单个算法进行比对。";
      if (!value) return "输入预期校验值后即可比对。";
      if (!/^[a-f\d]+$/i.test(value) || value.length!==digests[algorithm].length) return `请输入 ${digests[algorithm].length} 位十六进制校验值。`;
      if (phase!=="done") return "请先计算文件的校验值。";
      return value.toLowerCase()===digests[algorithm] ? "✓ 校验值匹配" : "× 校验值不匹配";
    }
    function render() {
      const running=phase==="running", done=phase==="done", top=win.querySelector(".xt-info-body")?.scrollTop||0;
      const algorithms=[["SHA-256","SHA-256 · 推荐"],["SHA-512","SHA-512"],["MD5","MD5 · 兼容"],["SHA-1","SHA-1 · 兼容"],["all","全部算法"]];
      win.innerHTML=titlebar("文件信息")+`<div class="xt-info-body"><header class="xt-id">${FM.doc("TXT",46)}<div><h2>勘景记录.txt</h2><p class="xt-sub">纯文本文档</p></div></header>
      <dl><dt>逻辑大小</dt><dd>60 字节</dd><dt>创建时间</dt><dd>2026年11月23日 09:41</dd><dt>修改时间</dt><dd>2026年11月23日 10:18</dd></dl>
      <details data-detail="path" ${pathOpen?"open":""}><summary>文件位置</summary><div class="xt-output">${path} ${link("拷贝路径","copy-path")}</div></details>
      <section class="xt-verify"><div class="xt-between"><h3>文件校验</h3>${select("algorithm",algorithms,algorithm,"校验算法",running)}</div>
      <p class="xt-sub" style="margin-top:6px">${["MD5","SHA-1","all"].includes(algorithm)?"MD5 和 SHA-1 仅用于兼容旧校验值。":"使用文件内容计算摘要，用于比对两个文件。"}</p>
      ${done?(all()?Object.keys(digests):[algorithm]).map(a=>`<div class="xt-result-block"><div class="xt-between"><strong>${a}</strong>${link("拷贝",`copy-${a}`)}</div><p class="xt-digest">${digests[a]}</p></div>`).join("")+(all()?link("拷贝全部","copy-all"):"")+`<p class="xt-sub" style="margin-top:8px">结果对应本次读取的文件内容。</p>`:
        `<div role="status" class="xt-result-status">${running?"正在读取示例文件…":phase==="cancelled"?"计算已取消。":"尚未计算校验值。"}</div>`}
      <details data-detail="compare" ${comparisonOpen?"open":""}><summary>比对校验值</summary><div><label class="xt-field"><span>预期校验值</span><input class="xt-compare xt-digest" data-field="expected" type="text" value="${esc(expected)}" spellcheck="false" ${all()||running?"disabled":""}></label><p class="xt-sub" data-comparison aria-live="polite">${compare()}</p></div></details></section></div>`+
      footer("",btn("关闭","close")+ (running?btn("取消计算","cancel"):btn(done?"重新计算":"计算校验值","calculate","xt-primary")));
      win.querySelector(".xt-info-body").scrollTop=top;
    }
    function calculate() {
      if (phase==="running") return;
      phase="running";render();
      timer=exampleTimer(win,()=>{phase="done";render();},650);
    }
    render();
    keys(win,leave,event=>{if(!event.target.closest("input,select,button,summary")){event.preventDefault();calculate();}});
    win.addEventListener("click",e=>{
      const action=e.target.closest("[data-do]")?.dataset.do;
      if(action==="close") {clearTimeout(timer);leave();}
      else if(action==="cancel") {clearTimeout(timer);phase="cancelled";render();}
      else if(action==="calculate") calculate();
      else if(action?.startsWith("copy-")) {
        const name=action.slice(5), value=name==="path"?path:name==="all"?Object.entries(digests).map(([k,v])=>`${k}: ${v}`).join("\n"):digests[name];
        selectable("拷贝示例文本",value);
      }
    });
    win.addEventListener("change",e=>{if(e.target.dataset.field==="algorithm"){algorithm=e.target.value;phase="idle";render();}});
    win.addEventListener("input",e=>{if(e.target.dataset.field==="expected"){expected=e.target.value;win.querySelector("[data-comparison]").textContent=compare();}});
    win.addEventListener("toggle",e=>{const d=e.target;if(d.dataset.detail==="path")pathOpen=d.open;if(d.dataset.detail==="compare")comparisonOpen=d.open;},true);
    host.addEventListener("fmleave",()=>clearTimeout(timer),{once:true});
  };

  const resourceNames={convert:"转换图片格式",compress:"压缩图片",resize:"调整图片尺寸",icons:"生成图标",stitch:"拼接图片",ocr:"识别图片文字",privacy:"移除隐私元数据"};
  const resourceDescriptions={
    convert:"选择输出格式，保存为新的图像。",compress:"保留原尺寸与格式，生成压缩副本。",resize:"等比调整至指定的最长边。",icons:"将图片适配为一组透明方形图标。",stitch:"按照排列顺序将图片拼合为 PNG。",ocr:"在本机识别文字，可编辑并保存结果。",privacy:"清理定位、相机信息及文字元数据。"
  };
  // Captured from this bundled JPEG with sips at each displayed quality step.
  // These are fixture measurements. FileMint's native compression pipeline owns its actual results.
  const inputBytes = 823801;
  const compressedSizes = [130433,137170,148691,167368,192477,221996,264566,308610,368222,423638,443064,503830,635566,711505,733463,824030,824030,847468,1514619];
  function sizeComparison(quality) {
    const bytes = compressedSizes[(Number(quality)-10)/5], delta = bytes-inputBytes;
    const n = value => value.toLocaleString("en-US");
    return `<div class="xt-result-block"><strong>示例编码对照</strong><p class="xt-sub">原图 ${n(inputBytes)} B<br>副本 ${n(bytes)} B<br>变化 ${delta>0?"+":""}${n(delta)} B</p><p class="xt-sub">这组样本由 macOS JPEG 编码器生成。</p></div>`;
  }
  const imagePath="images/coast.jpg";
  const photoNames=["北岸勘景.jpg","观景明信片.jpg"];
  const postcardText="North Coast\nField Notes\n沿岸勘景 · 11月23日";
  function postcard() { return '<div class="xt-ocrimage"><b>North Coast</b><p>Field Notes</p><p>沿岸勘景 · 11月23日</p></div>'; }
  views.resource = function(host, requested) {
    const win=shell(host,"resource","资源工具");
    const aliases={removeMetadata:"privacy",convertImage:"convert",compressImage:"compress",resizeImage:"resize",generateIcons:"icons"};
    const candidate=requested || window.FMResourceAction;
    let tool=(candidate in resourceNames ? candidate : aliases[candidate]) || "convert";
    window.FMResourceAction=undefined;
    let photo, format, quality, edge, direction, order, destination, edited, phase, timer;
    function reset() {
      photo=tool==="ocr"?1:0;format=tool==="icons"?"ICNS":"JPEG";quality="80";edge=tool==="stitch"?"1080":"1280";direction="vertical";order=[0,1];destination="same";edited="";phase=tool==="privacy"?"choose":"idle";
    }
    const inputIds=()=> (tool==="stitch" || tool==="ocr") ? order : [0];
    const choices=()=>tool==="icons"?["ICNS","ICO","PNG 图集"]:["JPEG","PNG","HEIC","TIFF"];
    const stem=()=>photoNames[0].replace(/\.jpg$/,"");
    function outputs() {
      return ({privacy:`${stem()}-clean.jpg`,convert:`${stem()}-converted.${format==="JPEG"?"jpg":format.toLowerCase()}`,compress:`${stem()}-compressed.jpg`,resize:`${stem()}-resized.${format==="JPEG"?"jpg":format.toLowerCase()}`,stitch:"北岸拼接.png",icons:format==="PNG 图集"?"北岸图标（PNG 文件夹）":`北岸图标.${format.toLowerCase()}`,ocr:"观景明信片.txt"})[tool];
    }
    function settings() {
      const busy=phase==="running", done=phase==="done";
      if (tool==="privacy") return `<h3>清理范围</h3><p class="xt-sub">移除 EXIF、GPS、相机信息和备注。副本将重新编码，画面中可见的信息会保留。</p><div class="xt-result-block"><strong>${phase==="choose"?"待选择文件":busy?"正在验证副本":phase==="cancelled"?"操作已取消":"✓ 元数据已移除"}</strong><p class="xt-sub xt-output">${done?esc(outputs()):"北岸勘景.jpg"}</p></div>`;
      if (tool==="ocr") return `<h3>识别结果</h3>${done && photo===0 ? '<p class="xt-sub">这张示例图中未识别到文字。</p>' : done ? `<label class="xt-field"><span>${photoNames[1]} · 可编辑</span><textarea class="xt-names" data-field="ocrText" spellcheck="false">${esc(edited)}</textarea></label>${link("拷贝文字","copy-text")}` : `<p class="xt-sub">支持简体中文与英语。识别后可在此修改文字。</p>`}`;
      if(done) return `<h3>处理结果</h3><div class="xt-result-block"><strong>✓ 已生成示例副本</strong><p class="xt-sub xt-output">${esc(outputs())}</p></div><p class="xt-sub" style="margin-top:10px">原文件已保留。</p>${tool==="compress"?sizeComparison(quality):""}`;
      let content="";
      if(["convert","resize","icons"].includes(tool)) content+=`<fieldset class="xt-imageset"><legend>输出格式</legend><div class="xt-format-list">${choices().map(f=>`<button class="xt-format" data-format="${f}" aria-pressed="${f===format}" type="button">${f}</button>`).join("")}</div>${format==="JPEG"?'<p class="xt-sub" style="margin-top:6px">透明区域将填充为白色。</p>':""}</fieldset>`;
      if(tool==="compress" || (["convert","resize"].includes(tool) && ["JPEG","HEIC"].includes(format))) content+=`<label class="xt-field"><span class="xt-between">图像质量 <b class="xt-number" data-quality>${quality}%</b></span><input data-field="quality" type="range" min="10" max="100" step="5" value="${quality}"></label>`;
      if(tool==="compress")content+=`<p class="xt-sub">保留原图格式与尺寸。实际大小在处理后比较。</p>`;
      if(tool==="resize")content+=field("edge","最长边（像素）",edge,"number")+'<p class="xt-sub">保持比例，小图保留原尺寸。</p>';
      if(tool==="icons")content+=`<p class="xt-sub">${format==="ICO"?"16、32、48、64、128、256 px":"16、32、64、128、256、512、1024 px"} · 图像居中适配透明底。</p>`;
      if(tool==="stitch")content+=`<div class="xt-field"><span>拼接方向</span><div class="xt-segments">${[["vertical","垂直"],["horizontal","水平"]].map(([v,t])=>`<button data-dir="${v}" aria-pressed="${direction===v}">${t}</button>`).join("")}</div></div>${field("edge",direction==="vertical"?"统一宽度（像素）":"统一高度（像素）",edge,"number")}${link("交换两张图片的顺序","reverse")}`;
      return `<fieldset class="xt-imageset" ${busy?"disabled":""}>${content}<label class="xt-field"><span>保存位置</span>${select("destination",[["same","各原文件所在文件夹"],["exports","导出（示例文件夹）"]],destination,"保存位置")}</label></fieldset>`;
    }
    function valid() {return !["resize","stitch"].includes(tool) || (/^\d+$/.test(edge) && +edge>0 && +edge<=16384);}
    function render() {
      const busy=phase==="running", done=phase==="done", ids=inputIds();
      win.innerHTML=titlebar("资源工具",select("tool",Object.entries(resourceNames),tool,"切换工具示例",busy))+
      heading("image",resourceNames[tool],resourceDescriptions[tool])+
      `<div class="xt-image-layout"><section class="xt-artpane"><div class="xt-photo">${photo===0?`<img src="${imagePath}" alt="有山脊和海岸的风景样本">`:postcard()}</div><div class="xt-art-details"><strong>${photoNames[photo]}</strong><span class="xt-sub xt-number">${photo===0?"1,920 × 1,201":"1,080 × 720"} px</span></div>
      <div class="xt-ts" aria-label="已选图片">${ids.map((id,i)=>`<button type="button" class="xt-thumb" data-photo="${id}" aria-label="第 ${i+1} 张，${photoNames[id]}" aria-pressed="${id===photo}">${id===0?`<img src="${imagePath}" alt="">`:'<span aria-hidden="true" class="xt-mini-card">N.</span>'}</button>`).join("")}<span class="xt-sub">${ids.length} 张图片</span></div></section>
      <aside class="xt-image-options">${settings()}</aside></div>`+
      footer(busy?"正在处理示例…":phase==="cancelled"?"已取消本次处理":tool==="stitch"?"按下方缩略图顺序拼接":"原文件始终保留",
      btn(busy?"取消处理":"关闭",busy?"cancel":"close")+(busy?"" : done ? (tool==="ocr"?btn("保存 TXT…","save-text","xt-primary",photo!==1 || !edited.trim()):btn("查看输出","output","xt-primary")):
        btn(tool==="privacy"?"选择示例图片…":tool==="ocr"?"识别文字":"开始处理","run","xt-primary",!valid())));
    }
    function run() {
      if(!valid() || phase==="running")return;
      phase="running";render();
      timer=exampleTimer(win,()=>{phase="done";if(tool==="ocr"){edited=postcardText;photo=1;}render();},650);
    }
    function closeOrCancel(){if(phase==="running"){clearTimeout(timer);phase="cancelled";render();}else leave();}
    function start() {
      if(tool==="privacy"){
        sheet("选择要清理的图片",`<p>北岸勘景.jpg</p><p class="xt-sub">选择后立即清理元数据，在原目录保存已验证的副本。</p><div class="xt-sheet-actions">${btn("取消","cancel")}${btn("选择并清理","choose","xt-primary")}</div>`,box=>{
          box.querySelector("[data-do=cancel]").onclick=FM.closeDialog;
          box.querySelector("[data-do=choose]").onclick=()=>{FM.closeDialog();run();};
        });
      }else run();
    }
    reset();render();
    keys(win,closeOrCancel,event=>{if(!event.target.closest("input,textarea,button,select") && phase==="idle"){event.preventDefault();start();}});
    win.addEventListener("click",e=>{
      const b=e.target.closest("button");if(!b)return;
      if(b.dataset.format){format=b.dataset.format;render();return;}
      if(b.dataset.dir){direction=b.dataset.dir;render();return;}
      if(b.dataset.photo!==undefined){photo=+b.dataset.photo;render();return;}
      const a=b.dataset.do;
      if(a==="close" || a==="cancel")closeOrCancel();
      else if(a==="run")start();
      else if(a==="reverse"){order.reverse();render();}
      else if(a==="copy-text") selectable("拷贝识别结果",edited);
      else if(a==="output" || a==="save-text"){
        sheet(a==="output"?"示例输出":"保存示例文本",`<p><strong>${esc(outputs())}</strong></p><p class="xt-sub">示例位置 · ${destination==="exports"?"导出":"海岸影集"}</p>${a==="save-text"?`<textarea readonly aria-label="文本内容">${esc(edited)}</textarea>`:""}<div class="xt-sheet-actions">${btn("完成","done","xt-primary")}</div>`,box=>{box.querySelector("[data-do=done]").onclick=FM.closeDialog;});
      }
    });
    win.addEventListener("input",e=>{
      const f=e.target.dataset.field;
      if(f==="quality"){quality=e.target.value;win.querySelector("[data-quality]").textContent=quality+"%";}
      if(f==="edge"){edge=e.target.value;win.querySelector("[data-do=run]").disabled=!valid();}
      if(f==="ocrText"){edited=e.target.value;win.querySelector("[data-do=save-text]").disabled=!edited.trim();}
    });
    win.addEventListener("change",e=>{
      if(e.target.dataset.field==="destination")destination=e.target.value;
      if(e.target.dataset.field==="tool"){tool=e.target.value;reset();render();}
    });
    host.addEventListener("fmleave",()=>clearTimeout(timer),{once:true});
  };

  const extras=window.FMTools ||= {};
  extras.open = function(scene, returnTo, action) {
    requestedCaller=returnTo;
    if (scene==="resource") window.FMResourceAction=action;
    FM.go(scene);
  };
  const appDefaults = new Map();
  extras.defaultApp = function(extension="jpg") {
    const ext = String(extension).replace(/^\./,"").toLowerCase();
    const byType = {
      jpg:["JPEG 图像","预览","照片","色彩同步实用工具"], jpeg:["JPEG 图像","预览","照片","色彩同步实用工具"],
      png:["PNG 图像","预览","照片","色彩同步实用工具"], pdf:["PDF 文档","预览","图书"],
      md:["Markdown 文档","文本编辑","Xcode"], csv:["CSV 文档","Numbers 表格","文本编辑"], txt:["纯文本文档","文本编辑","Xcode"]
    };
    const [type, ...apps]=byType[ext] || [ext.toUpperCase()+" 文档","文本编辑","Xcode"];
    const defaultApp=appDefaults.get(type)||apps[0];
    sheet("更改默认应用",`<p>为当前账户的所有${esc(type)}选择打开方式。</p><label class="xt-field"><span>搜索应用</span><input type="search" placeholder="应用名称" autocomplete="off"></label><div class="xt-apps"></div>`,box=>{
      const input=box.querySelector("input"), output=box.querySelector(".xt-apps"), content=output.parentElement;
      function matches(){return [defaultApp,...apps.filter(x=>x!==defaultApp)].filter(x=>x.includes(input.value.trim()));}
      function renderApps(){const filtered=matches();output.innerHTML=filtered.length ? filtered.map(app=>`<div class="xt-app"><strong>${esc(app)}</strong>${btn(app===defaultApp?"当前默认":"设为默认",esc(app),"",app===defaultApp)}</div>`).join("") : '<p class="xt-sub">没有匹配的示例应用。</p>';}
      input.focus();renderApps();
      input.oninput=renderApps;
      content.addEventListener("keydown",event=>{if(!["ArrowUp","ArrowDown"].includes(event.key))return;const buttons=[...output.querySelectorAll("button:not(:disabled)")];if(!buttons.length)return;event.preventDefault();const n=buttons.indexOf(document.activeElement);buttons[(n+(event.key==="ArrowDown"?1:-1)+buttons.length)%buttons.length].focus();});
      output.onclick=e=>{const b=e.target.closest("button");if(!b || b.disabled)return;const app=b.dataset.do;appDefaults.set(type,app);FM.closeDialog();FM.toast(`示例${type}默认使用${app}打开`);};
    });
  };
  extras.deleteSelection = function(items=["北岸勘景.jpg"], onDelete) {
    const count=Array.isArray(items)?items.length:(Number(items)||1);
    sheet(`彻底删除 ${count} 个项目？`,`<p>这些项目将跳过废纸篓，删除后无法撤销。</p><div class="xt-sheet-actions">${btn("取消","cancel")}${btn("彻底删除","delete","xt-danger")}</div>`,box=>{
      const cancel=box.querySelector("[data-do=cancel]");
      cancel.focus();cancel.onclick=FM.closeDialog;
      box.querySelector("[data-do=delete]").onclick=()=>{FM.closeDialog();if(typeof onDelete==="function")onDelete();FM.toast(`已从示例中删除 ${count} 个项目`);};
    });
  };

})();
