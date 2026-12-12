export const drawerPositions = [
  { id: 'topLeft', x: 0, y: 0, zh: '左上角', en: 'Top left' },
  { id: 'top', x: .5, y: 0, zh: '正上方', en: 'Top' },
  { id: 'topRight', x: 1, y: 0, zh: '右上角', en: 'Top right' },
  { id: 'left', x: 0, y: .5, zh: '正左', en: 'Left' },
  { id: 'right', x: 1, y: .5, zh: '正右', en: 'Right' },
  { id: 'bottomLeft', x: 0, y: 1, zh: '左下角', en: 'Bottom left' },
  { id: 'bottom', x: .5, y: 1, zh: '正下方', en: 'Bottom' },
  { id: 'bottomRight', x: 1, y: 1, zh: '右下角', en: 'Bottom right' }
]

export const demoDisplay = { width: 1728, height: 1117, menu: 37, dock: 72 }
const edge = 6

// FileDrawerPreferences.panelFrame(in:) with the simulator's menu bar and Dock.
export function drawerFrame({ x, y }) {
  const usableHeight = demoDisplay.height - demoDisplay.menu - demoDisplay.dock
  const width = Math.round(demoDisplay.width * 520 / 1440)
  const height = Math.round(usableHeight * .72)
  return {
    x: edge + (demoDisplay.width - width - 2 * edge) * x,
    y: demoDisplay.menu + edge + (usableHeight - height - 2 * edge) * y,
    width, height
  }
}

export function previewFrame(drawer) {
  const gap = 8
  const left = drawer.x - edge - gap
  const right = demoDisplay.width - (drawer.x + drawer.width) - edge - gap
  const beside = Math.max(left, right) >= 360
  const width = Math.min(620, beside ? Math.max(left, right) : demoDisplay.width - 2 * edge)
  const height = Math.min(760, drawer.height + 80)
  return {
    x: beside ? left >= right ? drawer.x - gap - width : drawer.x + drawer.width + gap : drawer.x + (drawer.width - width) / 2,
    y: Math.max(demoDisplay.menu + edge, Math.min(demoDisplay.height - demoDisplay.dock - edge - height, drawer.y + (drawer.height - height) / 2)),
    width, height
  }
}

const normalize = (value) => value.normalize('NFKD').replace(/\p{Diacritic}/gu, '').toLowerCase()

// Match the native location order. The last three locations have no number shortcut.
export const examplePlaces = [
  ['downloads', 'circleDown'], ['documents', 'file'], ['desktop', 'desktop'],
  ['applications', 'grid'], ['home', 'home'], ['pictures', 'image'],
  ['music', 'music'], ['movies', 'film'], ['public', 'people'],
  ['utilities', 'sliders'], ['library', 'book'], ['volumes', 'drive']
].map(([id, icon], index) => ({ id, icon, key: index < 9 ? String(index + 1) : null }))

export function filterExampleEntries(entries, query) {
  const terms = normalize(query).trim().split(/\s+/u).filter(Boolean)
  return entries.filter(({ name }) => {
    const normalizedName = normalize(name)
    return terms.every((term) => normalizedName.includes(term))
  })
}

export function sortExampleEntries(entries, order, lang, ascending = order === 'name' || order === 'kind') {
  const names = new Intl.Collator(lang, { numeric: true, sensitivity: 'base' })
  const direction = ascending ? 1 : -1
  const extension = ({ name, folder }) => folder || !name.includes('.') ? '' : name.split('.').at(-1)
  return [...entries].sort((a, b) => {
    let difference = 0
    if (order === 'name') difference = names.compare(a.name, b.name)
    if (order === 'size') difference = (a.bytes ?? -1) - (b.bytes ?? -1)
    if (order === 'kind') difference = names.compare(extension(a), extension(b))
    if (order === 'modified') difference = Number(a.id.startsWith('sample-')) - Number(b.id.startsWith('sample-'))
    // As in FileDrawerSearchIndex, equal metadata always falls back to ascending name.
    return difference ? direction * difference : names.compare(a.name, b.name)
  })
}

// All additions belong to this instance of the demo's sample tree.
export function addExampleEntry(tree, directory, id, kind, input) {
  const name = input.trim()
  if (!name || name === '.' || name === '..' || /[/\u0000-\u001f]/u.test(name)) return 'invalid'
  const key = (value) => value.normalize('NFC').toLowerCase()
  if (tree[directory].entries.some((entry) => key(entry.name) === key(name))) return 'duplicate'
  const entry = kind === 'folder' ? { id, name, folder: id } : { id, name, size: '0 B', bytes: 0, text: '' }
  if (entry.folder) tree[id] = { title: name, parent: directory, entries: [] }
  tree[directory].entries.push(entry)
  return entry
}

export function exampleFolders(lang) {
  const t = (zh, en) => lang === 'en' ? en : zh
  const titles = {
    home: t('示例空间', 'Demo Workspace'),
    downloads: t('下载', 'Downloads'),
    documents: t('文稿', 'Documents'),
    desktop: t('桌面', 'Desktop'),
    applications: t('应用程序', 'Applications'),
    pictures: t('图片', 'Pictures'),
    music: t('音乐', 'Music'),
    movies: t('影片', 'Movies'),
    public: t('公共', 'Public'),
    utilities: t('实用工具', 'Utilities'),
    library: t('资源库', 'Library'),
    volumes: t('宗卷', 'Volumes'),
    project: t('示例项目', 'Sample Project'),
    reference: t('参考资料', 'References'),
    layouts: t('排版稿', 'Layouts'),
    originals: t('摄影原片', 'Original Photos')
  }
  const folder = (id) => ({ id, name: titles[id], folder: id })
  const photo = { id: 'coast', name: t('海岸风景.jpg', 'Coastline.jpg'), size: '824 KB', bytes: 824000, image: true }
  const brief = {
    id: 'brief', name: t('项目简报.md', 'Project Brief.md'), size: '2 KB', bytes: 2000,
    text: t('# 项目简报\n\n整理踏勘照片、路线笔记与参考资料。',
      '# Project Brief\n\nOrganize the survey photos, route notes and references.')
  }
  const note = {
    id: 'note', name: t('现场笔记.md', 'Field Notes.md'), size: '1 KB', bytes: 1000,
    text: t('# 北岸步道\n\n从观景台沿海岸向北。记录步道入口、海蚀崖和回程路线。',
      '# North Shore Trail\n\nHead north from the lookout. Note the trailhead, sea cliffs and return route.')
  }
  const folderContents = (id, parent, entries) => ({ title: titles[id], parent, entries })
  const standardFolders = examplePlaces.map(({ id }) => id).filter(id => id !== 'home')
  return {
    ...Object.fromEntries(standardFolders.map(id => [id, folderContents(id, 'home', [])])),
    home: folderContents('home', null, standardFolders.map(folder)),
    downloads: folderContents('downloads', 'home', [{
      id: 'downloads-list', name: t('资料清单.txt', 'Reference List.txt'), size: '1 KB', bytes: 1000,
      text: t('采风笔记\n步道地图\n原始照片', 'Field notes\nTrail map\nOriginal photos')
    }]),
    documents: folderContents('documents', 'home', [folder('project'), brief]),
    desktop: folderContents('desktop', 'home', [note]),
    pictures: folderContents('pictures', 'home', [photo]),
    project: folderContents('project', 'documents', [
      folder('reference'), folder('layouts'), folder('originals'),
      {
        id: 'observations', name: t('采风笔记.txt', 'Observations.txt'), size: '1 KB', bytes: 1000,
        text: t('上午抵达北岸步道。沿观景台向北记录三处取景点。',
          'Arrive at the North Shore Trail in the morning. Record three viewpoints north of the lookout.')
      },
      photo,
      {
        id: 'shot-list', name: t('拍摄清单.csv', 'Shot List.csv'), size: '1 KB', bytes: 1000,
        text: t('地点,对象\n步道入口,路牌\n北岸,海蚀崖\n观景台,海岸全景',
          'Location,Subject\nTrailhead,Signpost\nNorth Shore,Sea cliffs\nLookout,Coastline')
      },
      brief, note
    ]),
    layouts: folderContents('layouts', 'project', [brief]),
    reference: folderContents('reference', 'project', [{
      id: 'map', name: t('步道地图.txt', 'Trail Map.txt'), size: '1 KB', bytes: 1000,
      text: t('观景台 → 木栈道 → 北岸步道入口', 'Lookout → Boardwalk → North Shore trailhead')
    }]),
    originals: folderContents('originals', 'project', [photo])
  }
}
