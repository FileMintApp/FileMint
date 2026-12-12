import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import test from 'node:test'
import {
  addExampleEntry, demoDisplay, drawerFrame, drawerPositions, exampleFolders, examplePlaces,
  filterExampleEntries, previewFrame, sortExampleEntries
} from '../.vitepress/theme/filedraw-demo.mjs'
import { genieClip, genieMesh, genieOpacity } from '../.vitepress/theme/filedraw-genie.mjs'

test('native adaptive sizing puts the drawer six points from the simulated usable screen edges', () => {
  const coordinates = {
    topLeft: [6, 43], top: [552, 43], topRight: [1098, 43],
    left: [6, 178], right: [1098, 178],
    bottomLeft: [6, 313], bottom: [552, 313], bottomRight: [1098, 313]
  }
  assert.equal(demoDisplay.width / demoDisplay.height, 3456 / 2234)
  assert.deepEqual(drawerPositions.map(({ id }) => id), Object.keys(coordinates))
  for (const position of drawerPositions) {
    const { x, y, width, height } = drawerFrame(position)
    assert.deepEqual([x, y, width, height], [...coordinates[position.id], 624, 726])
    assert.ok(position.zh && position.en)
  }
})

test('Quick Look stays inside the display and opens on the free side when there is room', () => {
  const bounds = Object.fromEntries(drawerPositions.map(position => [position.id, drawerFrame(position)]))
  assert.deepEqual(previewFrame(bounds.right), { x: 470, y: 161, width: 620, height: 760 })
  assert.deepEqual(previewFrame(bounds.topLeft), { x: 638, y: 43, width: 620, height: 760 })
  assert.deepEqual(previewFrame(bounds.top), { x: 6, y: 43, width: 538, height: 760 })
  assert.deepEqual(previewFrame(bounds.bottom), { x: 6, y: 279, width: 538, height: 760 })
})

test('every Genie mesh opens flat and lands as a 28-point miniature at its own anchor', () => {
  const closeEnough = (a, b) => Math.abs(a - b) < .00001
  for (const anchor of drawerPositions) {
    const frame = drawerFrame(anchor)
    const mesh = genieMesh(frame, anchor)
    const expanded = mesh.vertices(0)
    assert.ok(expanded.every((coordinate, index) => closeEnough(coordinate, mesh.uv[index])))
    const path = mesh.vertices(1)
    const xs = mesh.outline.map(index => path[index * 2])
    const ys = mesh.outline.map(index => path[index * 2 + 1])
    const w = Math.max(...xs) - Math.min(...xs)
    const h = Math.max(...ys) - Math.min(...ys)
    assert.ok(Math.abs(h * frame.height - 28) < .0001, anchor.id)
    assert.ok(closeEnough(w, h), anchor.id)
    assert.ok(closeEnough(Math.min(...xs), anchor.x * (1 - w)), anchor.id)
    assert.ok(closeEnough(Math.min(...ys), anchor.y * (1 - h)), anchor.id)
  }
  assert.equal(genieOpacity(0), 1)
  assert.equal(genieOpacity(.8), 1)
  assert.equal(genieOpacity(1), 0)
})

test('the Genie effect narrows the attached edge before the free edge moves', () => {
  const anchor = drawerPositions.find(({ id }) => id === 'right')
  const mesh = genieMesh(drawerFrame(anchor), anchor)
  const path = mesh.vertices(.3)
  assert.equal(path[0], 0)
  assert.equal(path[1], 0)
  assert.equal(path[64], 1)
  assert.ok(path[65] > .3)
  assert.ok(mesh.vertices(.65)[1] > 0)
})

test('the animated glass follows the mesh without filtering the rectangular desktop behind it', () => {
  for (const anchor of drawerPositions) {
    const mesh = genieMesh(drawerFrame(anchor), anchor)
    const vertices = mesh.vertices(.55)
    const clip = genieClip(mesh, vertices)
    const points = [...clip.matchAll(/([\d.]+)% ([\d.]+)%/g)]
    assert.equal(points.length, mesh.outline.length, anchor.id)
    mesh.outline.forEach((index, i) => {
      assert.ok(Math.abs(points[i][1] / 100 - vertices[index * 2]) < .00001, anchor.id)
      assert.ok(Math.abs(points[i][2] / 100 - vertices[index * 2 + 1]) < .00001, anchor.id)
    })
  }

  // A polygon alone doesn't constrain backdrop-filter in Chromium.
  const { compileStyle } = createRequire(import.meta.resolve('vitepress'))('vue/compiler-sfc')
  const file = new URL('../.vitepress/theme/filedraw-demo.css', import.meta.url)
  const { rawResult, errors } = compileStyle({ source: readFileSync(file, 'utf8'), filename: file.pathname, id: 'demo' })
  assert.deepEqual(errors, [])
  rawResult.root.walkDecls(/^(?:-webkit-)?backdrop-filter$/, declaration => {
    if (declaration.value !== 'none') assert.doesNotMatch(declaration.parent.selector, /\.fd-genie/)
  })
})

test('the sample sidebar follows native location order and numbered shortcuts in both languages', () => {
  const order = ['downloads', 'documents', 'desktop', 'applications', 'home', 'pictures',
    'music', 'movies', 'public', 'utilities', 'library', 'volumes']
  assert.deepEqual(examplePlaces.map(({ id }) => id), order)
  assert.deepEqual(examplePlaces.map(({ key }) => key), ['1', '2', '3', '4', '5', '6', '7', '8', '9', null, null, null])
  for (const lang of ['zh', 'en']) {
    const tree = exampleFolders(lang)
    assert.deepEqual(tree.home.entries.map(({ folder }) => folder), order.filter(id => id !== 'home'))
    for (const id of order) assert.ok(tree[id].title, id)
  }
})

test('both locales show the same sample tree with browsable folders and previewable files', () => {
  const chinese = exampleFolders('zh')
  const english = exampleFolders('en')
  assert.deepEqual(Object.keys(chinese), Object.keys(english))
  for (const [id, directory] of Object.entries(chinese)) {
    const translated = english[id]
    assert.notEqual(directory.title, translated.title)
    assert.equal(directory.parent, translated.parent)
    assert.deepEqual(directory.entries.map((entry) => entry.id), translated.entries.map((entry) => entry.id))
    for (const entry of translated.entries) {
      if (entry.folder) assert.equal(english[entry.folder].parent, id)
      else assert.ok(entry.image || entry.text)
    }
  }
  assert.equal(chinese.project.entries.find(({ id }) => id === 'coast').name, '海岸风景.jpg')
  assert.equal(english.project.entries.find(({ id }) => id === 'coast').name, 'Coastline.jpg')
})

test('folder search matches all terms against file names, preserving the listing order', () => {
  const english = exampleFolders('en').project.entries
  assert.deepEqual(filterExampleEntries(english, '　 '), english)
  assert.deepEqual(filterExampleEntries(english, 'ＪＰＧ coast').map(({ id }) => id), ['coast'])
  assert.deepEqual(filterExampleEntries(english, 'bríef project').map(({ id }) => id), ['brief'])
  assert.deepEqual(filterExampleEntries(english, 'trail'), [])
  assert.deepEqual(filterExampleEntries(exampleFolders('zh').project.entries, '.md 简报').map(({ id }) => id), ['brief'])
  assert.deepEqual(filterExampleEntries(english, 'photo jpg'), [])
})

test('sorts the visible files numerically by size and naturally by name without mutating the sample tree', () => {
  const entries = [
    { name: 'Shot 10.jpg', bytes: 800 }, { name: 'Folder' }, { name: 'Shot 2.jpg', bytes: 10 }
  ]
  const names = list => list.map(entry => entry.name)
  assert.deepEqual(names(sortExampleEntries(entries, 'name', 'en')), ['Folder', 'Shot 2.jpg', 'Shot 10.jpg'])
  assert.deepEqual(names(sortExampleEntries(entries, 'size', 'en')), ['Shot 10.jpg', 'Shot 2.jpg', 'Folder'])
  assert.deepEqual(names(sortExampleEntries(entries, 'kind', 'en')), ['Folder', 'Shot 2.jpg', 'Shot 10.jpg'])
  assert.deepEqual(names(entries), ['Shot 10.jpg', 'Folder', 'Shot 2.jpg'])
})

test('reversing a filtered sort preserves ascending tie breaks and clearing restores the full sorted sample', () => {
  for (const lang of ['zh', 'en']) {
    const folder = exampleFolders(lang).project
    const empty = addExampleEntry({ project: folder }, 'project', 'sample-1', 'file', 'Day 2.md')
    const entries = folder.entries
    const sorted = (order, ascending, query = '') => sortExampleEntries(filterExampleEntries(entries, query), order, lang, ascending)
    const matches = sorted('size', true, '.md')
    assert.deepEqual(matches.map(entry => entry.id), ['sample-1', 'note', 'brief'])
    const restored = sorted('size', true)
    assert.equal(restored.length, entries.length)
    assert.equal(restored.filter(entry => !entry.folder)[0], empty)
    assert.equal(restored.at(-1).id, 'coast')
    assert.equal(sorted('modified', false)[0], empty)
    assert.equal(sorted('modified', true).at(-1), empty)
    assert.deepEqual(sorted('name', false), sorted('name', true).reverse())
    const markdown = sorted('name', true, '.md')
    assert.deepEqual(sorted('kind', false, '.md'), markdown)
    assert.deepEqual(sorted('kind', true, '.md'), markdown)
  }
})

test('sample creation supports browsing and preview and is confined to one in-memory session', () => {
  const tree = exampleFolders('en')
  const original = exampleFolders('en')
  const group = addExampleEntry(tree, 'project', 'sample-1', 'folder', '  Photos  ')
  const file = addExampleEntry(tree, group.folder, 'sample-2', 'file', 'Notes.txt')
  assert.equal(tree[group.folder].title, 'Photos')
  assert.equal(tree[group.folder].parent, 'project')
  assert.equal(tree.project.entries.at(-1), group)
  assert.deepEqual(tree[group.folder].entries, [file])
  assert.equal(file.text, '')
  assert.equal(addExampleEntry(tree, group.folder, 'unused', 'file', 'NOTES.txt'), 'duplicate')
  for (const invalid of ['', '.', '..', 'a/b']) {
    assert.equal(addExampleEntry(tree, 'project', 'unused', 'folder', invalid), 'invalid')
  }
  assert.equal(tree.unused, undefined)
  assert.equal(original['sample-1'], undefined)
  assert.deepEqual(tree.project.entries.slice(0, -1), original.project.entries)
})
