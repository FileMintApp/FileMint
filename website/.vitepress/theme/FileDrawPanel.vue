<script setup>
import { computed, nextTick, ref, watch } from 'vue'
import { withBase } from 'vitepress'
import DemoIcon from './FileDrawDemoIcon.vue'
import { addExampleEntry, exampleFolders, examplePlaces, filterExampleEntries, sortExampleEntries } from './filedraw-demo.mjs'

const props = defineProps({
  lang: { type: String, required: true }, open: Boolean, ready: Boolean, pinned: Boolean
})
const emit = defineEmits(['close', 'update:pinned'])
const t = (zh, en) => props.lang === 'en' ? en : zh
const coast = withBase('/images/coast-720.webp')
const folders = ref(exampleFolders(props.lang))
const saved = ref(['project'])
const folderId = ref('project')
const folder = computed(() => folders.value[folderId.value])
const history = ref(['project'])
const cursor = ref(0)
const path = computed(() => {
  const ids = []
  for (let id = folderId.value; id; id = folders.value[id].parent) ids.unshift(id)
  return ids
})
const currentPlace = computed(() => path.value.findLast(id => saved.value.includes(id) || examplePlaces.some(place => place.id === id)))
const query = ref('')
const composing = ref(false)
const sort = ref('name')
const ascending = ref(true)
const sorts = computed(() => ({ name: t('名称', 'Name'), kind: t('类型', 'Kind'), size: t('大小', 'Size'), modified: t('修改时间', 'Modified') }))
watch(sort, field => { ascending.value = field === 'name' || field === 'kind' })
const view = ref('list')
const rows = computed(() => sortExampleEntries(filterExampleEntries(folder.value.entries, query.value), sort.value, props.lang, ascending.value))
const selection = ref('coast')
const selected = computed(() => rows.value.find(entry => entry.id === selection.value))
const canPreview = computed(() => !!selected.value && !selected.value.folder)
const scope = computed(() => !selected.value ? t('当前目录', 'Current folder') :
  selected.value.folder ? t('已选文件夹', 'Selected folder') : t('已选文件', 'Selected file'))
const files = computed(() => rows.value.filter(entry => !entry.folder))
const sidebarOpen = ref(true)
const autoPreview = ref(false)
const quickLook = ref(false)
const overlay = ref('')
const filterActions = ref('')
const kind = ref('file')
const name = ref('')
const nameError = ref('')
const examplePath = ref('')
let serial = 0

const drawer = ref(null)
const body = ref(null)
const list = ref(null)
const breadcrumbs = ref(null)
const search = ref(null)
const close = ref(null)
const peek = ref(null)
const peekClose = ref(null)
const popover = ref(null)
const actionSearch = ref(null)
const nameField = ref(null)
let popoverOpener

const resultCount = computed(() => {
  const n = rows.value.length
  const total = folder.value.entries.length
  if (selected.value) return t('已选 1 项', '1 selected')
  if (query.value) return t(n + ' / ' + total + ' 项', n + ' of ' + total)
  return t(n + ' 项', n === 1 ? '1 item' : n + ' items')
})
const ext = entry => entry.name.includes('.') ? entry.name.split('.').at(-1).toUpperCase().slice(0, 4) : 'TXT'
const dateLabel = entry => entry.id.startsWith('sample-') ? t('本次体验', 'This session') : '2026/11/28'
const previewText = entry => entry.text || t('空白文档', 'Empty document')
const draftName = type => type === 'folder' ? t('未命名文件夹', 'Untitled folder') : t('未命名.txt', 'Untitled.txt')
const folderChoices = computed(() => {
  const locations = [...examplePlaces.map(place => place.id), ...saved.value]
  if (overlay.value === 'locations') return locations.map(id => [id, folders.value[id]])
  return Object.entries(folders.value).filter(([id]) => overlay.value !== 'save' || !locations.includes(id))
})
const actions = computed(() => {
  const copy = { id: 'copy', name: t('拷贝示例路径', 'Copy sample path'), icon: 'copy' }
  let choices
  if (selected.value?.folder) {
    choices = [{ id: 'open', name: t('打开文件夹', 'Open folder'), icon: 'folder', hint: '↩' }, copy]
  } else if (selected.value) {
    choices = [copy, { id: 'preview', name: t('快速查看', 'Quick Look'), icon: 'eye', hint: t('空格', 'Space') }]
  } else {
    choices = [
      { id: 'folder', name: t('新建文件夹…', 'New Folder…'), icon: 'folderPlus' }, copy,
      { id: 'search', name: t('搜索当前文件夹', 'Search this folder'), icon: 'search', hint: '⌘F' },
      { id: 'file', name: t('新建文件…', 'New File…'), icon: 'file' }
    ]
  }
  const destination = selected.value?.folder ?? (!selected.value ? folderId.value : null)
  if (destination && !examplePlaces.some(place => place.id === destination) && !saved.value.includes(destination)) {
    choices.push({ id: 'save', name: t('添加到常用位置', 'Add to saved folders'), icon: 'star' })
  }
  return filterExampleEntries(choices, filterActions.value)
})

function focusFiles() {
  if (!props.ready) return
  const row = list.value?.querySelector('[aria-pressed="true"]') ?? list.value?.querySelector('button')
  const target = row ?? list.value ?? close.value
  target?.focus({ preventScroll: true })
  if (!row) return
  const top = row.offsetTop
  const bottom = top + row.offsetHeight
  if (top < list.value.scrollTop) list.value.scrollTop = top
  else if (bottom > list.value.scrollTop + list.value.clientHeight) list.value.scrollTop = bottom - list.value.clientHeight
}
defineExpose({ focusFiles, focusSearch, togglePreview, toggleActions, quickLook, canPreview, overlay, snapshotSource: () => body.value })

function select(entry) {
  selection.value = entry?.id ?? null
  if (!entry || entry.folder) quickLook.value = false
}

watch(query, () => {
  if (!selected.value) select(null)
  if (list.value) list.value.scrollTop = 0
})
watch(() => props.open, (isOpen) => {
  if (!isOpen) {
    overlay.value = ''
    quickLook.value = false
  }
})

function showFolder(id, departed) {
  folderId.value = id
  query.value = ''
  overlay.value = ''
  quickLook.value = false
  examplePath.value = ''
  select(departed ? folder.value.entries.find(entry => entry.folder === departed) : null)
  nextTick(() => {
    if (breadcrumbs.value) breadcrumbs.value.scrollLeft = breadcrumbs.value.scrollWidth
    if (list.value) list.value.scrollTop = 0
    focusFiles()
  })
}
function navigate(id, departed) {
  if (id !== folderId.value) {
    history.value = [...history.value.slice(0, cursor.value + 1), id]
    cursor.value += 1
  }
  showFolder(id, departed)
}
function step(delta) {
  cursor.value += delta
  showFolder(history.value[cursor.value])
}
function up() {
  if (folder.value.parent) navigate(folder.value.parent, folderId.value)
}
function openEntry(entry) {
  if (!entry) return
  if (entry.folder) navigate(entry.folder)
  else {
    select(entry)
    showPreview()
  }
}
function showPreview() {
  if (!selected.value || selected.value.folder) return
  overlay.value = ''
  quickLook.value = true
  nextTick(() => {
    if (!peek.value) return
    const a = peek.value.getBoundingClientRect()
    const b = drawer.value.getBoundingClientRect()
    if (a.left < b.right && a.right > b.left && a.top < b.bottom && a.bottom > b.top) {
      peekClose.value?.focus({ preventScroll: true })
    } else focusFiles()
  })
}
function closePreview() {
  quickLook.value = false
  nextTick(focusFiles)
}
function togglePreview() {
  if (quickLook.value) closePreview()
  else showPreview()
}
function nextPreview(delta) {
  const index = files.value.indexOf(selected.value)
  select(files.value[(index + delta + files.value.length) % files.value.length])
}

function showOverlay(type, trigger, newKind = 'file') {
  popoverOpener = trigger
  quickLook.value = false
  filterActions.value = ''
  nameError.value = ''
  if (type === 'new') {
    kind.value = newKind
    name.value = draftName(newKind)
  }
  overlay.value = type
  nextTick(() => {
    if (type === 'new') { nameField.value?.focus(); nameField.value?.select() }
    else if (type === 'actions') actionSearch.value?.focus({ preventScroll: true })
    else (popover.value?.querySelector('.fd-command') ?? popover.value?.querySelector('header button'))?.focus({ preventScroll: true })
  })
}
function dismissOverlay() {
  overlay.value = ''
  nextTick(() => popoverOpener?.isConnected ? popoverOpener.focus({ preventScroll: true }) : focusFiles())
}
function toggleActions(trigger) {
  if (overlay.value === 'actions') dismissOverlay()
  else if (!overlay.value) showOverlay('actions', trigger)
}
function pickPlace(id) {
  if (overlay.value === 'save') saved.value.push(id)
  navigate(id)
}
function createEntry() {
  const entry = addExampleEntry(folders.value, folderId.value, 'sample-' + ++serial, kind.value, name.value)
  if (typeof entry === 'string') {
    nameError.value = entry === 'duplicate' ? t('这个名称已被使用。', 'That name is already in use.') : t('请输入有效的名称。', 'Enter a valid name.')
    nameField.value?.focus()
    return
  }
  query.value = ''
  select(entry)
  overlay.value = ''
  nextTick(focusFiles)
}
function copyPath(entry) {
  const names = path.value.map(id => folders.value[id].title)
  if (entry) names.push(entry.name)
  examplePath.value = '/' + names.join('/')
  overlay.value = ''
  nextTick(focusFiles)
}
function refresh() {
  folder.value.entries = [...folder.value.entries]
  nextTick(focusFiles)
}
function focusSearch() {
  overlay.value = ''
  nextTick(() => { search.value?.focus({ preventScroll: true }); search.value?.select() })
}
function clearSearch() {
  if (composing.value) return
  query.value = ''
  focusSearch()
}
function runAction(id) {
  if (id === 'folder' || id === 'file') {
    showOverlay('new', popoverOpener, id)
    return
  }
  overlay.value = ''
  if (id === 'copy') copyPath(selected.value)
  if (id === 'preview') showPreview()
  if (id === 'open') openEntry(selected.value)
  if (id === 'search') focusSearch()
  if (id === 'save') {
    saved.value.push(selected.value?.folder ?? folderId.value)
    nextTick(focusFiles)
  }
}

function onKey(event) {
  if (event.defaultPrevented || event.isComposing) return
  const { key, target, altKey, ctrlKey, metaKey, shiftKey } = event
  const stop = () => { event.preventDefault(); event.stopPropagation() }
  const command = (metaKey || ctrlKey) && !altKey && !shiftKey
  if (key === 'Escape') {
    stop()
    if (overlay.value) dismissOverlay()
    else if (target === search.value) focusFiles()
    else if (quickLook.value) closePreview()
    else emit('close')
    return
  }
  if (command && key.toLowerCase() === 'k' && (!overlay.value || overlay.value === 'actions')) {
    stop()
    if (!event.repeat) toggleActions(target)
    return
  }
  if (overlay.value) {
    if (event.ctrlKey || event.metaKey || event.altKey || overlay.value === 'new') return
    const choices = [...popover.value.querySelectorAll('.fd-command')]
    if (key === 'Enter' && target === actionSearch.value && actions.value.length) {
      stop(); runAction(actions.value[0].id)
    } else if (choices.length && (key === 'ArrowDown' || key === 'ArrowUp')) {
      stop()
      const idx = choices.indexOf(target)
      const offset = key === 'ArrowDown' ? 1 : -1
      choices[idx < 0 ? (offset > 0 ? 0 : choices.length - 1) : (idx + offset + choices.length) % choices.length].focus()
    }
    return
  }
  if (command) {
    const place = examplePlaces.find(place => place.key === key)
    if (key.toLowerCase() === 'f') { stop(); focusSearch() }
    else if (key === '0' && target.tagName !== 'INPUT') { stop(); showOverlay('locations', target) }
    else if (key.toLowerCase() === 'l') { stop(); sidebarOpen.value = !sidebarOpen.value }
    else if (key.toLowerCase() === 'r') { stop(); refresh() }
    else if (key.toLowerCase() === 'o' && selected.value && target.tagName !== 'INPUT') { stop(); openEntry(selected.value) }
    else if (place && target.tagName !== 'INPUT') { stop(); navigate(place.id) }
    return
  }
  if ((metaKey || ctrlKey) && shiftKey && !altKey) {
    if (key.toLowerCase() === 'p') { stop(); if (!event.repeat) emit('update:pinned', !props.pinned) }
    return
  }
  if (metaKey || ctrlKey || altKey || shiftKey || target.tagName === 'SELECT') return
  if (quickLook.value && peek.value?.contains(target) && ['ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown'].includes(key)) {
    stop(); nextPreview(key === 'ArrowLeft' || key === 'ArrowUp' ? -1 : 1); return
  }
  if (target === search.value && key === 'Enter' && rows.value.length) {
    stop(); select(rows.value[0]); nextTick(focusFiles); return
  }
  const row = target.closest('[data-entry]')
  if (!row) return
  const i = rows.value.findIndex(entry => entry.id === row.dataset.entry)
  if (i < 0) return
  const entry = rows.value[i]
  if (key === 'ArrowDown' || key === 'ArrowUp') {
    stop()
    const delta = key === 'ArrowUp' ? -1 : 1
    const from = selected.value ? i : delta > 0 ? -1 : 0
    if (quickLook.value) nextPreview(delta)
    else select(rows.value[(from + delta + rows.value.length) % rows.value.length])
    nextTick(focusFiles)
  } else if (key === 'ArrowLeft' && folder.value.parent) {
    stop(); up()
  } else if (key === 'Enter' || (key === 'ArrowRight' && entry.folder)) {
    stop(); openEntry(entry)
  } else if (key === ' ' && !entry.folder) {
    stop()
    if (!event.repeat) { select(entry); togglePreview() }
  }
}
</script>

<template>
  <section id="fd-drawer" ref="drawer" class="fd-drawer fd-window" aria-labelledby="fd-drawer-title"
    :inert="!ready" :aria-hidden="!ready || undefined" @keydown="onKey">
    <div ref="body" class="fd-window-body" :inert="!!overlay">
      <header class="fd-drawer-head">
        <span class="fd-head-icon"><DemoIcon name="drawer" /></span><h2 id="fd-drawer-title">{{ t('文件抽屉', 'File Drawer') }}</h2>
        <button class="fd-new fd-trailing" type="button" aria-haspopup="dialog" @click="showOverlay('new', $event.currentTarget)"><DemoIcon name="plus" />{{ t('新建', 'New') }}<DemoIcon name="down" /></button>
        <button type="button" class="fd-icon-button fd-pin" :aria-label="t('固定抽屉', 'Pin drawer')" :aria-pressed="pinned"
          :title="t('点击桌面后保持抽屉打开', 'Keep the drawer open when clicking the desktop')" @click="emit('update:pinned', !pinned)"><DemoIcon name="pin" /></button>
        <button ref="close" type="button" class="fd-icon-button" :aria-label="t('收起抽屉', 'Close drawer')" :title="t('收起抽屉', 'Close drawer')" @click="emit('close')"><DemoIcon name="close" /></button>
      </header>
      <div class="fd-nav">
        <button type="button" class="fd-icon-button" :aria-label="t('位置侧栏', 'Locations sidebar')" :aria-expanded="sidebarOpen" aria-controls="fd-places"
          :title="t('位置侧栏', 'Locations sidebar') + ' (⌘L)'" @click="sidebarOpen = !sidebarOpen"><DemoIcon name="sidebar" /></button>
        <button type="button" class="fd-icon-button" :aria-label="t('后退', 'Back')" :title="t('后退', 'Back')" :disabled="cursor === 0" @click="step(-1)"><DemoIcon name="back" /></button>
        <button type="button" class="fd-icon-button" :aria-label="t('前进', 'Forward')" :title="t('前进', 'Forward')" :disabled="cursor === history.length - 1" @click="step(1)"><DemoIcon name="forward" /></button>
        <button type="button" class="fd-icon-button" :aria-label="t('上一级', 'Parent folder')" :title="t('上一级', 'Parent folder')" :disabled="!folder.parent" @click="up"><DemoIcon name="parent" /></button>
        <nav ref="breadcrumbs" class="fd-path" :aria-label="t('当前路径', 'Current folder path')">
          <span class="fd-path-root" aria-hidden="true">/</span>
          <template v-for="id in path" :key="id"><DemoIcon name="forward" /><button type="button" :aria-current="id === folderId ? 'location' : undefined" @click="navigate(id)">{{ folders[id].title }}</button></template>
        </nav>
        <button type="button" class="fd-icon-button" :aria-label="t('拷贝当前示例文件夹路径', 'Copy sample folder path')" :title="t('拷贝当前示例文件夹路径', 'Copy sample folder path')" @click="copyPath()"><DemoIcon name="copy" /></button>
        <button type="button" class="fd-icon-button" :aria-label="t('选择示例文件夹', 'Choose a sample folder')" :title="t('选择示例文件夹', 'Choose a sample folder')" @click="showOverlay('places', $event.currentTarget)"><DemoIcon name="folder" /></button>
        <button type="button" class="fd-icon-button" :aria-label="t('刷新', 'Refresh')" :title="t('刷新', 'Refresh')" @click="refresh"><DemoIcon name="refresh" /></button>
      </div>
      <div class="fd-columns">
        <aside v-show="sidebarOpen" id="fd-places" class="fd-places" :lang="lang" :aria-label="t('常用位置', 'Locations')">
          <button type="button" class="fd-location-menu" aria-haspopup="dialog" aria-keyshortcuts="Meta+0 Control+0"
            :title="t('前往位置', 'Go to location')" @click="showOverlay('locations', $event.currentTarget)">
            {{ t('常用位置', 'Locations') }}<DemoIcon name="down" /><small aria-hidden="true">⌘0</small>
          </button>
          <div class="fd-place-list">
            <button v-for="place in examplePlaces" :key="place.id" type="button" :aria-keyshortcuts="place.key ? 'Meta+' + place.key : undefined"
              :aria-current="place.id === currentPlace ? 'location' : undefined" @click="navigate(place.id)">
              <DemoIcon :name="place.icon" /><span>{{ place.id === 'home' ? t('主文件夹', 'Home') : folders[place.id].title }}</span><small v-if="place.key" aria-hidden="true">⌘{{ place.key }}</small>
            </button>
            <h3 class="fd-saved-title">{{ t('已存文件夹', 'Saved folders') }}</h3>
            <button v-for="id in saved" :key="id" type="button" :title="folders[id].title" :aria-current="id === currentPlace ? 'location' : undefined" @click="navigate(id)">
              <span class="fd-folder" aria-hidden="true"></span><span>{{ folders[id].title }}</span>
            </button>
          </div>
          <button type="button" class="fd-add-place" @click="showOverlay('save', $event.currentTarget)"><DemoIcon name="folderPlus" />{{ t('添加文件夹…', 'Add folder…') }}</button>
        </aside>
        <div class="fd-browser">
          <div class="fd-directory">
            <span class="fd-folder" aria-hidden="true"></span><h3 :title="folder.title">{{ folder.title }}</h3>
            <div class="fd-display-options fd-trailing">
              <label class="fd-selector fd-sort" :title="t('排序方式', 'Sort by')"><span aria-hidden="true">{{ sorts[sort] }}</span><select v-model="sort" :aria-label="t('排序方式', 'Sort by')">
                <option v-for="(label, id) in sorts" :key="id" :value="id">{{ label }}</option>
              </select></label>
              <button class="fd-icon-button fd-direction" type="button" :aria-label="ascending ? t('改为降序', 'Sort descending') : t('改为升序', 'Sort ascending')"
                :title="ascending ? t('改为降序', 'Sort descending') : t('改为升序', 'Sort ascending')" @click="ascending = !ascending">
                <DemoIcon name="parent" :style="{ transform: ascending ? '' : 'rotate(180deg)' }" />
              </button>
              <label class="fd-selector" :title="t('显示方式', 'View as')"><DemoIcon :name="view === 'list' ? 'actions' : view === 'icons' ? 'grid' : 'compact'" /><select v-model="view" :aria-label="t('显示方式', 'View as')">
                <option value="list">{{ t('列表', 'List') }}</option><option value="icons">{{ t('图标', 'Icons') }}</option><option value="compact">{{ t('紧凑', 'Compact') }}</option>
              </select></label>
            </div>
          </div>
          <div class="fd-search fd-find">
            <button type="button" class="fd-icon-button" :aria-label="t('搜索文件名', 'Find in folder')" @click="focusSearch"><DemoIcon name="search" /></button>
            <input ref="search" v-model="query" type="search" autocomplete="off" aria-keyshortcuts="Meta+F Control+F"
              :aria-label="t('搜索当前文件夹', 'Search this folder')" :placeholder="t('搜索当前文件夹', 'Search this folder')"
              @compositionstart="composing = true" @compositionend="composing = false">
            <button v-if="query" type="button" class="fd-icon-button fd-clear" :aria-label="t('清除搜索', 'Clear search')" :disabled="composing" @click="clearSearch"><DemoIcon name="close" /></button>
            <kbd v-else aria-hidden="true">⌘F</kbd>
          </div>
          <ul ref="list" class="fd-files" :data-view="view" tabindex="-1" :aria-label="t('文件列表', 'Files')">
            <li v-for="(entry, i) in rows" :key="entry.id">
              <button type="button" class="fd-entry" :data-entry="entry.id" :aria-pressed="entry.id === selection" :tabindex="selected ? (entry.id === selection ? 0 : -1) : (i === 0 ? 0 : -1)"
                :title="entry.name" @click="select(entry)" @dblclick="openEntry(entry)">
                <span v-if="entry.folder" class="fd-folder" aria-hidden="true"></span>
                <span v-else class="fd-paper" :data-ext="ext(entry)" aria-hidden="true"><b>{{ ext(entry) }}</b></span>
                <span class="fd-filename">{{ entry.name }}</span><small>{{ entry.folder ? t('文件夹', 'Folder') : entry.size }}</small><small class="fd-modified">{{ dateLabel(entry) }}</small>
              </button>
            </li>
            <li v-if="!rows.length" class="fd-empty">
              <DemoIcon :name="query ? 'search' : 'folder'" />
              <strong>{{ query ? t('没有匹配的项目', 'No matching items') : t('文件夹为空', 'This folder is empty') }}</strong>
              {{ query ? t('试试减少关键词，或清除搜索。', 'Try fewer words or clear the search.') : t('点按「新建」添加文件或文件夹。', 'Use New to add a file or folder.') }}
            </li>
          </ul>
          <aside v-if="autoPreview && selected && !selected.folder" class="fd-inline-preview" :aria-label="t('自动预览', 'Automatic preview')">
            <header><b>{{ selected.name }}</b><button type="button" :aria-label="t('关闭自动预览', 'Close automatic preview')" @click="autoPreview = false; nextTick(focusFiles)"><DemoIcon name="close" /></button></header>
            <img v-if="selected.image" :src="coast" :alt="t('北岸海岸线', 'North Shore coastline')"><pre v-else>{{ previewText(selected) }}</pre>
          </aside>
        </div>
      </div>
      <div v-if="examplePath" class="fd-feedback">
        <p role="status">{{ t('示例路径', 'Sample path') }} <code>{{ examplePath }}</code></p>
        <button type="button" class="fd-icon-button" :aria-label="t('关闭路径提示', 'Dismiss path')" @click="examplePath = ''; nextTick(focusFiles)"><DemoIcon name="close" /></button>
      </div>
      <footer class="fd-foot">
        <span role="status" :class="{ 'fd-selected-count': selected }">{{ resultCount }}</span>
        <button type="button" class="fd-foot-button fd-trailing" :aria-expanded="overlay === 'actions'" aria-haspopup="dialog" @click="toggleActions($event.currentTarget)"><DemoIcon name="more" />{{ t('操作', 'Actions') }}<kbd aria-hidden="true">⌘K</kbd></button>
        <button type="button" class="fd-icon-button" :aria-label="t('快捷键用法', 'Keyboard shortcuts')" aria-haspopup="dialog" @click="showOverlay('keys', $event.currentTarget)"><DemoIcon name="keyboard" /></button>
        <label class="fd-switch"><input v-model="autoPreview" type="checkbox" role="switch"><i aria-hidden="true"></i><span>{{ t('自动预览', 'Auto preview') }}</span></label>
      </footer>
    </div>

    <template v-if="overlay">
      <div class="fd-shield" aria-hidden="true" @click="dismissOverlay"></div>
      <section ref="popover" class="fd-popover" :data-kind="overlay" role="dialog" aria-labelledby="fd-pop-title">
        <header>
          <span v-if="overlay === 'actions' && selected && !selected.folder" class="fd-paper" :data-ext="ext(selected)" aria-hidden="true"><b>{{ ext(selected) }}</b></span>
          <span v-else-if="overlay !== 'new'" class="fd-folder" aria-hidden="true"></span>
          <DemoIcon v-else name="plus" />
          <div><small>{{ overlay === 'actions' ? scope : folder.title }}</small>
            <h3 id="fd-pop-title">{{ overlay === 'actions' ? (selected?.name || folder.title) : overlay === 'new' ? t('新建示例项目', 'New sample item') : overlay === 'save' ? t('添加已存文件夹', 'Add a saved folder') : overlay === 'locations' ? t('前往位置', 'Go to location') : overlay === 'keys' ? t('快捷键用法', 'Keyboard shortcuts') : t('选择示例文件夹', 'Choose a sample folder') }}</h3>
          </div>
          <button class="fd-icon-button fd-trailing" type="button" :aria-label="t('关闭面板', 'Close panel')" @click="dismissOverlay"><DemoIcon name="close" /></button>
        </header>
        <template v-if="overlay === 'actions'">
          <label class="fd-search"><DemoIcon name="search" /><input ref="actionSearch" v-model="filterActions" type="search" :placeholder="t('搜索操作', 'Search actions')" :aria-label="t('搜索操作', 'Search actions')"></label>
          <button v-for="action in actions" :key="action.id" type="button" class="fd-command" @click="runAction(action.id)"><DemoIcon :name="action.icon" />{{ action.name }}<small>{{ action.hint }}</small></button>
          <p v-if="!actions.length" class="fd-empty">{{ t('没有匹配的操作', 'No matching actions') }}</p>
        </template>
        <form v-else-if="overlay === 'new'" class="fd-new-form" @submit.prevent="createEntry">
          <label>{{ t('类型', 'Kind') }}<select v-model="kind" @change="name = draftName(kind); nameError = ''">
            <option value="file">{{ t('文本文件', 'Text file') }}</option><option value="folder">{{ t('文件夹', 'Folder') }}</option>
          </select></label>
          <label>{{ t('名称', 'Name') }}<input ref="nameField" v-model="name" autocomplete="off" :aria-invalid="!!nameError" :aria-describedby="nameError ? 'fd-name-error' : undefined" @input="nameError = ''"></label>
          <p v-if="nameError" id="fd-name-error" role="alert">{{ nameError }}</p>
          <button type="submit">{{ t('创建', 'Create') }}</button>
        </form>
        <dl v-else-if="overlay === 'keys'" class="fd-window-shortcuts">
          <div><dt>{{ t('搜索文件夹', 'Search folder') }}</dt><dd><kbd>⌘F</kbd></dd></div>
          <div><dt>{{ t('快速查看', 'Quick Look') }}</dt><dd><kbd>{{ t('空格', 'Space') }}</kbd></dd></div>
          <div><dt>{{ t('文件操作', 'File actions') }}</dt><dd><kbd>⌘K</kbd></dd></div>
        </dl>
        <div v-else class="fd-choice-list">
          <button v-for="[id, place] in folderChoices" :key="id" type="button" class="fd-command" @click="pickPlace(id)">
            <DemoIcon name="folder" />{{ id === 'home' && overlay === 'locations' ? t('主文件夹', 'Home') : place.title }}
            <DemoIcon v-if="id === currentPlace" name="check" class="fd-trailing" />
          </button>
          <p v-if="!folderChoices.length" class="fd-empty">{{ t('示例文件夹均已添加', 'All sample folders are saved') }}</p>
        </div>
      </section>
    </template>
  </section>
  <section v-if="ready && quickLook && selected && !selected.folder" id="fd-peek" ref="peek" class="fd-window fd-peek" aria-labelledby="fd-peek-title" @keydown="onKey">
    <header>
      <button ref="peekClose" type="button" class="fd-icon-button fd-peek-close" :aria-label="t('关闭快速查看', 'Close Quick Look')" @click="closePreview"><DemoIcon name="close" /></button>
      <h2 id="fd-peek-title">{{ selected.name }}</h2><span>{{ rows.indexOf(selected) + 1 }} / {{ rows.length }}</span>
    </header>
    <div class="fd-peek-content" :data-image="!!selected.image">
      <img v-if="selected.image" :src="coast" :alt="t('北岸步道与海岸线', 'North Shore trail and coastline')" width="720" height="450">
      <pre v-else>{{ previewText(selected) }}</pre>
    </div>
    <footer>
      <span>{{ t('快速查看', 'Quick Look') }} <kbd>Esc</kbd></span>
      <button type="button" class="fd-icon-button fd-trailing" :aria-label="t('预览上一项', 'Preview previous file')" :disabled="files.length < 2" @click="nextPreview(-1)"><DemoIcon name="up" /></button>
      <button type="button" class="fd-icon-button" :aria-label="t('预览下一项', 'Preview next file')" :disabled="files.length < 2" @click="nextPreview(1)"><DemoIcon name="down" /></button>
    </footer>
  </section>
</template>

<style src="./filedraw-panel.css"></style>
