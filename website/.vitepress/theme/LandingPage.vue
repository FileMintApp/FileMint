<script setup lang="ts">
import { computed, nextTick, ref } from 'vue'
import { withBase } from 'vitepress'
import AppIcon from './FileDrawDemoIcon.vue'
import LatestRelease from './LatestRelease.vue'
import { LATEST_RELEASE_URL } from './release.mjs'

const props = withDefaults(defineProps<{ lang?: 'zh' | 'en' }>(), { lang: 'zh' })
const t = (zh: string, en: string) => props.lang === 'en' ? en : zh
const page = (name: string) => withBase(`${t('', '/en')}/${name}.html`)
const guide = (zh: string, en: string) => `${page('guide')}#${t(zh, en)}`
const drawerGuide = computed(() => guide('file-drawer', 'file-drawer'))
const drawerDemo = computed(() => page('filedraw-demo'))
const searchGuide = computed(() => guide('用快捷搜索找到操作、模板和设置', 'find-actions-templates-and-settings-with-quick-search'))

function capture(name: string, width: number, height: number, zh: string, en: string) {
  return { src: withBase(`/images/current/${name}-${props.lang}.webp`), alt: t(zh, en), width, height }
}
const workspaces = computed(() => ({
  drawer: {
    label: 'FileDraw', name: t('FileDraw 文件抽屉', 'FileDraw for macOS'), icon: 'drawer',
    line: t('文件就在', 'Your files, right'), accent: t('屏幕边缘。', 'at the edge.'),
    text: t('开启 FileDraw 后，按 ⌃⌥D 就能从手头的 App 打开文件夹。按空格预览文件，再把路径拷贝回正在写的文档。', 'Once FileDraw is enabled, press ⌃⌥D to open a folder over the app you’re using. Preview a file with Space, then copy its path back into your document.'),
    photo: capture('drawer', 1312, 1064, 'FileDraw 的位置侧栏、当前目录和文件列表', 'FileDraw with its locations sidebar, current folder and file list'),
    link: drawerGuide.value
  },
  create: {
    label: t('新建文件', 'New File'), name: t('Finder · 新建文件', 'Finder · New File'), icon: 'plus',
    line: t('在当前目录', 'A new file,'), accent: t('写下第一行。', 'right here.'),
    text: t('在 Finder 的文件夹空白处点右键，选「新建文件…」。填好文件名、格式和第一段内容，按 ⌘↩ 创建。', 'Right-click the background of a Finder folder and choose New File…. Set the name and format, write the first few lines, then press ⌘↩ to create.'),
    photo: capture('create', 1160, 1120, '新建文件面板中的名称、格式、保存位置与内容编辑区', 'The New File panel with name, format, destination and starter content'),
    link: page('new-file')
  },
  templates: {
    label: t('模板库', 'Templates'), name: t('模板与类型', 'Templates & Types'), icon: 'file',
    line: t('给下一份文档', 'Give the next file'), accent: t('留个开头。', 'a familiar start.'),
    text: t('把常用的 Markdown 开头存成模板，或导入一份 Word、Excel 文档。下次从 Finder 就能在当前目录创建独立副本。', 'Save the opening of a Markdown brief, or import a Word or Excel document. Next time, create a fresh copy in the folder where you’re working.'),
    photo: capture('templates', 1800, 1246, '模板与类型窗口中的模板库、所选模板和检查器', 'The template library with its selected template and inspector'),
    link: guide('保存常用模板', 'save-reusable-templates')
  },
  images: {
    label: t('图片工具', 'Images'), name: t('资源工具 · 调整尺寸', 'Resource Tools · Resize Image'), icon: 'image',
    line: t('选好图片，', 'Prepare an image.'), accent: t('另存一份。', 'Keep the original.'),
    text: t('在本机预览图片，调整输出参数，再保存一份副本。也可以拼接多张图，或用 OCR 提取照片里的文字。', 'Preview an image on your Mac, adjust its output settings and save a separate copy. Stitch several images together or extract text from a photo with OCR.'),
    photo: capture('resource', 1800, 1315, '调整图片尺寸窗口中的海岸照片预览、尺寸参数与输出位置', 'Resize Image with a coastal photograph, size controls and output destination'),
    link: guide('处理图片与提取文字', 'process-images-and-extract-text')
  },
  apps: {
    label: t('使用 App 打开', 'Open with App'), name: t('Finder · 使用 App 打开', 'Finder · Open with App'), icon: 'grid',
    line: t('把这个目录', 'Open this folder'), accent: t('交给编辑器。', 'in your editor.'),
    text: t('添加你常用的编辑器或终端，选择它在 Finder 菜单中的位置。下次从当前文件夹或选中的项目直接打开。', 'Add your editor or terminal and choose where it appears in the Finder menu. Open the current folder or selected items in that app.'),
    photo: capture('open-with', 1800, 1246, '使用 App 打开设置，可添加自己的应用并安排菜单位置', 'Open with App settings for adding your own apps and choosing menu placement'),
    link: guide('用自己的-app-打开项目或当前文件夹', 'open-selected-items-or-the-current-folder-with-your-apps')
  },
  search: {
    label: t('快捷搜索', 'Quick Search'), name: t('快捷搜索', 'Quick Search'), icon: 'search',
    line: t('键入几个字，', 'A few keys to'), accent: t('找到下个动作。', 'your next action.'),
    text: t('搜索新建操作、已启用的模板、常用位置和设置。在「通用」开启可自定义的 ⌃⌥K 后，从其他 App 也能唤出搜索。', 'Find a creation action, enabled template, favorite or setting. Enable the customizable ⌃⌥K shortcut in General to open search from another app.'),
    photo: capture('search', 1360, 1000, '快捷搜索的输入框、类别和结果列表', 'Quick Search with its search field, categories and results'),
    link: searchGuide.value
  }
}))
const scenes = computed(() => Object.values(workspaces.value))
const active = ref(0)
const scene = computed(() => scenes.value[active.value])
const tabs = ref<HTMLDivElement>()
function onTabKey(event: KeyboardEvent, index: number) {
  const last = scenes.value.length - 1
  let next: number
  switch (event.key) {
    case 'ArrowRight': next = index === last ? 0 : index + 1; break
    case 'ArrowLeft': next = index === 0 ? last : index - 1; break
    case 'Home': next = 0; break
    case 'End': next = last; break
    default: return
  }
  event.preventDefault()
  active.value = next
  tabs.value?.querySelectorAll('button')[next]?.focus()
}

type Photo = ReturnType<typeof capture>
const dialog = ref<HTMLDialogElement>()
const enlarged = ref<Photo>()
async function enlarge(photo: Photo) {
  enlarged.value = photo
  await nextTick()
  dialog.value?.showModal()
}
const drawerViews = computed(() => [
  { title: t('按名称筛选文件', 'Filter the open folder'), photo: capture('drawer-search', 1312, 1064, '文件抽屉按输入的名称筛选当前文件夹', 'FileDraw filtering the open folder by name') },
  { title: t('查看选中项的操作', 'See actions for a selection'), photo: capture('drawer-actions', 1312, 1064, '文件抽屉为当前选区打开操作面板', 'The action palette open for a selected item in FileDraw') }
])
const tools = computed(() => [
  {
    title: t('批量重命名', 'Batch Rename'), link: guide('批量重命名', 'batch-rename'),
    photo: capture('rename', 1800, 1279, '批量重命名窗口并排显示原名和预览的新名称', 'Batch Rename showing original and proposed names side by side'),
    text: t('给同一文件夹中的一组文件编号，逐行核对新旧名称。扩展名受到保护，名称冲突会阻止执行；需要时可以预览并撤销最近一次成功的重命名。', 'Number a batch in one folder and compare the old and new names side by side. Extensions stay protected and conflicts block the rename. Preview and undo the last successful batch when needed.'),
    scope: t('本地可写 APFS · 2–1,000 个项目', 'Local writable APFS · 2–1,000 items')
  },
  {
    title: t('文件信息与校验值', 'File Info & checksums'), link: guide('文件信息与校验值', 'file-info-and-checksums'),
    photo: capture('info', 1200, 1184, '文件信息窗口中的文件属性和校验值控件', 'File Info showing file properties and checksum controls'),
    text: t('先查看一个文件的大小、类型和日期。需要核对下载时，再计算 SHA-256 等校验值，拷贝结果，或粘贴预期值进行比对。', 'Check a file’s size, kind and dates. When you need to verify a download, calculate a checksum such as SHA-256. Copy the result or paste the expected value to compare.'),
    scope: t('单个普通文件 · 四种校验算法', 'One regular file · Four checksum algorithms')
  }
])
const actions = computed(() => [
  { title: t('新建与模板', 'Creation & templates'), text: t('从文本或 Office 模板开始，也能把剪贴板里的文字或图片存成文件。', 'Start with a text or Office template, or save copied text or an image as a file.'), link: workspaces.value.create.link },
  { title: t('拷贝文件内容', 'Copy File Contents'), text: t('按需开启后，右键即可拷贝完整的受支持文本。源文件与解码后的文本各限 8 MiB。', 'Enable this tool to copy a supported text file from Finder. The source and decoded text are each limited to 8 MiB.'), link: guide('拷贝文件内容', 'copy-file-contents') },
  { id: 'resources', title: t('图片与 OCR', 'Images & OCR'), text: t('转换、压缩、缩放、生成图标、拼接、识别文字，或清理隐私元数据。', 'Convert, compress, resize, generate icons, stitch, recognize text or remove private metadata.'), link: workspaces.value.images.link },
  { title: t('常用位置', 'Favorite Locations'), text: t('收藏项目文件夹或常用文件，在 Finder 或快捷搜索中再次找到它们。', 'Save project folders and frequently used files, then find them from Finder or Quick Search.'), link: guide('保存和查找常用文件-夹', 'save-and-find-favorite-locations') },
  { title: t('使用 App 打开', 'Open with App'), text: t('把常用编辑器和终端加进 Finder 菜单。应用列表和菜单位置由你配置。', 'Put the editors and terminals you use in Finder. Choose the apps and their menu positions.'), link: workspaces.value.apps.link },
  { title: t('外观与菜单', 'Appearance & menus'), text: t('选择浅色、深色或跟随系统，再调整强调色与 Finder 菜单图标。', 'Choose light, dark or system appearance, then set the accent color and Finder menu icons.'), link: guide('调整外观与更新', 'appearance-and-updates') }
])
const questions = computed(() => [
  [t('支持哪些 Mac？', 'Which Macs are supported?'), t('当前稳定版支持 macOS 13 或更新系统的 M 系列 Mac。Intel 机型请参阅安装指南中的历史版本说明。', 'The stable app supports M-series Macs running macOS 13 or later. The installation guide covers historical Intel builds.')],
  [t('怎样在 Finder 看见菜单？', 'How do I enable the Finder menu?'), t('在系统设置中启用 FileMint 的 Finder 扩展，再检查当前文件夹是否在菜单显示范围内。操作文件需要相应的访问授权。', 'Enable the FileMint Finder extension in System Settings and include the folder in the configured menu scope. Grant access when a file operation needs it.')],
  [t('FileMint 怎样收费？', 'How is FileMint licensed?'), t('个人、教育、研究及其他非商业用途免费。商业使用须事先取得书面授权，或单独购买商业许可。', 'Personal, educational, research and other non-commercial use is free. Commercial use requires prior written authorization or a separate commercial license.')]
])
const video = withBase('/videos/filedraw-walkthrough-en.mp4')
const poster = withBase('/images/current/walkthrough-poster.webp')
const productIcon = withBase('/apple-touch-icon.png')
</script>

<template>
  <main class="mint-home">
    <dialog ref="dialog" class="capture-dialog" :aria-label="t('界面截图', 'Interface screenshot')"
      @click="($event.target === dialog) && dialog?.close()">
      <form method="dialog"><button autofocus>{{ t('关闭预览', 'Close preview') }} <span aria-hidden="true">×</span></button></form>
      <img v-if="enlarged" v-bind="enlarged">
    </dialog>

    <section class="masthead frame" :aria-label="t('探索工作区', 'Explore the workspaces')">
      <div id="workflows" ref="tabs" class="scene-tabs" role="tablist" :aria-label="t('切换工作区', 'Choose a workspace')">
        <button v-for="(item, i) in scenes" :id="`workspace-tab-${i}`" :key="item.label" type="button" role="tab"
          aria-controls="workspace-panel" :aria-selected="active === i" :tabindex="active === i ? 0 : -1"
          @click="active = i" @keydown="onTabKey($event, i)"><AppIcon :name="item.icon" />{{ item.label }}</button>
      </div>
      <div id="workspace-panel" role="tabpanel" :aria-labelledby="`workspace-tab-${active}`" tabindex="0" class="desktop-scene">
        <div class="hero-copy">
          <p class="hero-product"><img :src="productIcon" width="32" height="32" alt="">{{ scene.name }}</p>
          <h1>{{ scene.line }}<br><em>{{ scene.accent }}</em></h1>
          <p class="hero-description">{{ scene.text }}</p>
          <div class="hero-actions">
            <a class="button-primary" :href="LATEST_RELEASE_URL"><AppIcon name="download" />{{ t('下载 macOS 版', 'Download for Mac') }}</a>
            <a v-if="active === 0" class="button-secondary" :href="drawerDemo">{{ t('体验 FileDraw', 'Try FileDraw') }} <AppIcon name="arrow" /></a>
            <a v-else class="button-secondary" :href="scene.link">{{ t('使用指南', 'Read the guide') }} <AppIcon name="arrow" /></a>
          </div>
          <p class="hero-compat">macOS 13+ <span>·</span> {{ t('M 系列 Mac', 'M-series Macs') }} <span>·</span> <LatestRelease :lang="lang" /></p>
          <a v-if="active === 0" class="hero-watch" href="#file-drawer-demo"><AppIcon name="play" />{{ t('观看实机演示', 'Watch the walkthrough') }}</a>
        </div>
        <figure class="hero-window">
          <img class="coast" :src="withBase('/images/coast-1500.webp')"
            :srcset="`${withBase('/images/coast-720.webp')} 720w, ${withBase('/images/coast-1500.webp')} 1500w`"
            sizes="(max-width: 760px) calc(100vw - 40px), 680px"
            fetchpriority="high" width="1500" height="938" alt="">
          <button type="button" @click="enlarge(scene.photo)" :aria-label="t('放大截图', 'Enlarge screenshot') + ' · ' + scene.label">
            <img v-bind="scene.photo" :fetchpriority="active === 0 ? 'high' : undefined">
            <span class="hero-zoom" aria-hidden="true"><AppIcon name="expand" /></span>
          </button>
          <figcaption>{{ scene.label }} <span aria-hidden="true">·</span> {{ t('实机截图', 'App screenshot') }}</figcaption>
        </figure>
      </div>
    </section>

    <section id="file-drawer" class="section-band wrap walkthrough">
      <div class="chapter-copy">
        <p class="overline">FileDraw</p>
        <h2>{{ t('按名查找，', 'From folder') }}<br><em>{{ t('就地预览。', 'to file.') }}</em></h2>
        <p>{{ t('FileMint 运行时，抽屉可以从其他 App 上方打开。在「扩展功能 → 文件抽屉」开启它，再授权要浏览的文件夹。文件抽屉默认关闭。', 'Open the drawer over the app you’re using while FileMint is running. It starts off. Turn it on in Extensions → File Drawer and grant access to the folders you want to browse.') }}</p>
        <dl class="key-list">
          <div><dt><kbd>⌃⌥D</kbd></dt><dd>{{ t('打开文件抽屉', 'Open FileDraw') }}</dd></div>
          <div><dt><kbd>⌘F</kbd></dt><dd>{{ t('按名称筛选当前目录', 'Filter the current folder') }}</dd></div>
          <div><dt><kbd>{{ t('空格', 'Space') }}</kbd></dt><dd>{{ t('快速查看选中的文件', 'Preview with Quick Look') }}</dd></div>
          <div><dt><kbd>⌘K</kbd></dt><dd>{{ t('显示选中项操作', 'Show selection actions') }}</dd></div>
        </dl>
        <div class="drawer-links">
          <a class="text-link" :href="drawerDemo">{{ t('在线体验 FileDraw', 'Try FileDraw online') }} →</a>
          <a class="text-link" :href="drawerGuide">{{ t('设置与键盘操作', 'Setup and keyboard shortcuts') }} ↗</a>
        </div>
      </div>
      <div class="walkthrough-media">
        <figure id="file-drawer-demo" class="film">
          <video controls playsinline preload="none" :poster="poster" width="1920" height="1080"
            aria-labelledby="film-name" aria-describedby="film-description">
            <source :src="video" type="video/mp4">
            <a :href="video">{{ t('打开 MP4', 'Open MP4') }}</a>
          </video>
          <figcaption><strong id="film-name">{{ t('FileDraw 操作实录', 'FileDraw walkthrough') }}</strong><span>{{ t('21 秒 · 英文界面 · 无声', '21 seconds · English interface · Silent') }}</span></figcaption>
        </figure>
        <p id="film-description" class="film-description">{{ t('从屏幕边缘打开抽屉，进入文件夹、搜索、快速查看，再调出文件操作，关闭并重新打开。', 'Open the drawer from the edge, enter a folder, search, preview a file and bring up its actions. Close and reopen the drawer.') }}</p>
        <div class="drawer-stills">
          <button v-for="item in drawerViews" :key="item.title" type="button" @click="enlarge(item.photo)">
            <img v-bind="item.photo" alt="" loading="lazy">
            <span>{{ item.title }}</span><span class="expand" aria-hidden="true">⤢</span>
          </button>
        </div>
      </div>
    </section>

    <section id="quick-search" class="search-band">
      <div id="quick-actions" class="wrap search-layout">
        <div class="chapter-copy">
          <p class="overline">{{ t('快捷搜索', 'Quick Search') }}</p>
          <h2>{{ t('下一份草稿，', 'From a few keys') }}<br><em>{{ t('从键盘开始。', 'to a fresh draft.') }}</em></h2>
          <p>{{ t('输入模板名，用方向键选中结果，按回车进入草稿。快捷搜索也能找到新建操作、常用位置和设置页。', 'Type a template name, select it with the arrow keys and press Return to open a draft. You can also find creation actions, saved favorites and settings pages.') }}</p>
          <div class="keycaps" role="img" aria-label="Control + Option + K"><kbd>⌃</kbd><kbd>⌥</kbd><kbd>K</kbd></div>
          <p class="shortcut-note">{{ t('全局快捷键默认关闭，可在「通用」启用或更改。FileMint 运行时可用。', 'The global shortcut starts off. Enable or customize it in General. FileMint must be running.') }}</p>
          <a class="text-link" :href="searchGuide">{{ t('查看快捷搜索指南', 'Quick Search guide') }} ↗</a>
        </div>
        <button class="search-capture" type="button" @click="enlarge(workspaces.search.photo)" :aria-label="t('放大快捷搜索截图', 'Enlarge Quick Search screenshot')">
          <img v-bind="workspaces.search.photo" loading="lazy">
        </button>
      </div>
    </section>

    <section id="file-tools" class="section-band wrap">
      <header class="section-intro"><div><p class="overline">Finder</p><h2>{{ t('整理与核对', 'Organize and verify') }}</h2></div>
        <p>{{ t('在「文件（夹）工具」中启用需要的操作。这两项默认关闭，可以分别添加到 Finder 菜单。', 'Enable the actions you need in File & Folder Tools. Both start off and can be added to Finder independently.') }}</p>
      </header>
      <div class="tool-pair">
        <article v-for="tool in tools" :key="tool.title">
          <button class="tool-capture" type="button" @click="enlarge(tool.photo)" :aria-label="t('放大截图', 'Enlarge screenshot') + ' · ' + tool.title">
            <img v-bind="tool.photo" loading="lazy">
          </button>
          <p class="tool-scope">{{ tool.scope }}</p>
          <h3><a :href="tool.link">{{ tool.title }} <span aria-hidden="true">↗</span></a></h3>
          <p>{{ tool.text }}</p>
        </article>
      </div>
    </section>

    <section id="features" class="section-band wrap directory">
      <div id="finder" class="chapter-copy"><p class="overline">FileMint</p><h2>{{ t('Finder 工具箱', 'The Finder toolkit') }}</h2>
        <a class="text-link" :href="page('guide')">{{ t('打开完整使用指南', 'Open the user guide') }} ↗</a>
      </div>
      <ul><li v-for="action in actions" :id="action.id" :key="action.title"><a :href="action.link">
        <div><h3>{{ action.title }}</h3><p>{{ action.text }}</p></div><span aria-hidden="true">↗</span>
      </a></li></ul>
    </section>

    <section id="privacy" class="privacy-band"><div class="wrap privacy-layout">
      <div><p class="overline">{{ t('隐私与权限', 'Privacy & permissions') }}</p><h2>{{ t('文件留在你的 Mac。', 'Your files stay on your Mac.') }}</h2></div>
      <div><p>{{ t('新建、批量改名、图片处理与 OCR 都在本机完成。只有你选择粘贴时，FileMint 才读取剪贴板；只有打开目录时，抽屉才列出其中的文件。', 'Creation, batch renaming, image processing and OCR run locally. FileMint reads the clipboard when you choose a paste action and lists a folder’s contents when you open it in the drawer.') }}</p>
        <p>{{ t('无需账号，也不收集使用分析。自动更新检查默认开启，每七天最多一次。你可以在「通用」关闭，也可以自行决定何时下载。', 'No account or usage analytics. Automatic update checks run at most once a week. You can switch them off in General and choose when to download.') }}</p>
        <a class="text-link" :href="page('privacy')">{{ t('阅读隐私说明', 'Read the privacy policy') }} ↗</a>
      </div>
    </div></section>

    <section id="faq" class="section-band wrap directory faq">
      <div class="chapter-copy"><h2>{{ t('安装前', 'Before you install') }}</h2><a class="text-link" :href="page('install')">{{ t('安装指南', 'Installation guide') }} ↗</a></div>
      <div>
        <details v-for="question in questions" :key="question[0]"><summary>{{ question[0] }}</summary><p>{{ question[1] }}</p></details>
        <details id="roadmap"><summary>{{ t('未来计划', 'What’s on the roadmap?') }}</summary>
          <div class="roadmap-content"><slot /></div>
        </details>
      </div>
    </section>

    <section id="download" class="wrap download-band">
      <img :src="productIcon" width="76" height="76" loading="lazy" alt="">
      <div><h2>{{ t('下载 FileMint', 'Get FileMint') }}</h2><p>{{ t('M 系列 Mac · macOS 13 或更高版本 · 非商业使用免费', 'M-series Macs · macOS 13 or later · Free for non-commercial use') }}</p></div>
      <div class="download-links"><a class="button-primary" :href="LATEST_RELEASE_URL">{{ t('下载 macOS 版', 'Download for Mac') }} ↓</a><LatestRelease :lang="lang" /></div>
    </section>
  </main>
</template>
