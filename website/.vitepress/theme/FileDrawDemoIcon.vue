<script setup>
defineProps({ name: { type: String, required: true } })

// Outline glyphs shared by the website workspaces and the FileDraw demo.
const paths = {
  pointer: 'M3 2.5 21.5 14l-8.7 1.2L8 22Z',
  lock: 'M7 10V7a5 5 0 1 1 10 0v3M5 10h14a1 1 0 0 1 1 1v9a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1v-9a1 1 0 0 1 1-1Zm7 4v3',
  drawer: 'M3 5h18v14H3zM15 5v14m2-9h1m-1 3h1',
  sidebar: 'M3 4h18v16H3zM9 4v16M5.5 8h1m-1 3h1',
  close: 'M6 6l12 12M18 6 6 18',
  back: 'm15 5-7 7 7 7',
  forward: 'm9 5 7 7-7 7',
  parent: 'M12 20V4m-6 6 6-6 6 6',
  download: 'M12 3v12m-5-5 5 5 5-5M4 16v5h16v-5',
  file: 'M6 3h8l4 4v13a1 1 0 0 1-1 1H6a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1Zm7 0v5h5M8 12h7m-7 4h6',
  desktop: 'M3 4h18v13H3zM12 17v3m-4 1h8',
  image: 'M4 4h16v16H4zM4 16l5-5 4 4 3-3 4 4M15 8h.01',
  folder: 'M3 7V5a1 1 0 0 1 1-1h5l2 2h9a1 1 0 0 1 1 1v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7Zm0 2h18',
  search: 'M16.5 16.5l4 4M18 10.5a7.5 7.5 0 1 1-15 0 7.5 7.5 0 0 1 15 0Z',
  eye: 'M2 12q10-14 20 0-10 14-20 0Zm13 0a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z',
  actions: 'M4 6h1m3 0h12M4 12h1m3 0h12M4 18h1m3 0h12',
  more: 'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0ZM7 12h.1m4.9 0h.1m4.9 0h.1',
  copy: 'M8 8h12v13H8Zm8-3V3H3v14h2',
  apple: 'M12 6.6c-.2-2.6 2-5.1 4.6-5.4.2 2.6-2 5.3-4.6 5.4ZM19.9 8.5c-3.5 2.1-3.2 7 .8 8.5-1 2.5-2.9 5.5-4.9 5.5-1.3 0-2-.8-3.7-.8s-2.4.8-3.7.8c-2.5 0-5.7-5.4-5.7-9.6 0-3.7 2.4-6.2 5.4-6.2 1.6 0 2.8 1 3.8 1 1.1 0 2.6-1.1 4.3-1.1 1.6 0 2.9.6 3.7 1.9Z',
  wifi: 'M.6 8.2a16.7 16.7 0 0 1 22.8 0l-2.5 2.6a13 13 0 0 0-17.8 0Zm4 4.2a10.8 10.8 0 0 1 14.8 0L17 15a7.3 7.3 0 0 0-10 0Zm4 4.2a5 5 0 0 1 6.8 0L12 20.3Z',
  battery: 'M3.5 6.5h14a2.8 2.8 0 0 1 2.8 2.8v5.4a2.8 2.8 0 0 1-2.8 2.8h-14a2.8 2.8 0 0 1-2.8-2.8V9.3a2.8 2.8 0 0 1 2.8-2.8Zm0 1.1a1.7 1.7 0 0 0-1.7 1.7v5.4a1.7 1.7 0 0 0 1.7 1.7h14a1.7 1.7 0 0 0 1.7-1.7V9.3a1.7 1.7 0 0 0-1.7-1.7ZM21.5 10a2.1 2.1 0 0 1 0 4ZM4 8.7h11a1 1 0 0 1 1 1v4.6a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V9.7a1 1 0 0 1 1-1Z',
  pin: 'm15 3 6 6-3 1-3 5 .1 2-1.5 1.5-3.9-3.9-6 6-.9-.9 6-6-3.9-3.9L7.4 7l2 .1 5-3Z',
  plus: 'M12 5v14M5 12h14',
  down: 'm6 9 6 6 6-6',
  up: 'm6 15 6-6 6 6',
  sort: 'M7 20V4M3 8l4-4 4 4m6-4v16m-4-4 4 4 4-4',
  grid: 'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
  compact: 'M4 5h16M4 10h16M4 15h16M4 20h16',
  link: 'm10 13 4-4m-6 6-1 1a3.5 3.5 0 0 1-5-5l4-4a3.5 3.5 0 0 1 5 0m2 2 1-1a3.5 3.5 0 1 1 5 5l-4 4a3.5 3.5 0 0 1-5 0',
  play: 'M8 4.5v15L20 12Z',
  book: 'M12 6c-3-2-6-2-10-1v14c4-1 7-1 10 1 3-2 6-2 10-1V5c-4-1-7-1-10 1Zm0 0v14',
  arrow: 'M5 12h14m-6-6 6 6-6 6',
  expand: 'M9 4H4v5m11-5h5v5M4 15v5h5m11-5v5h-5',
  home: 'm2 11 10-8 10 8m-3-1v11h-5v-7h-4v7H5V10',
  music: 'M9 17V6l11-3v11M9 17c0 1.4-1.4 2.5-3 2.5S3 18.4 3 17s1.4-2.5 3-2.5 3 1.1 3 2.5Zm11-3c0 1.4-1.4 2.5-3 2.5s-3-1.1-3-2.5 1.4-2.5 3-2.5 3 1.1 3 2.5Z',
  film: 'M3 4h18v16H3zM7 4v16M17 4v16M3 9h4m10 0h4M3 15h4m10 0h4',
  people: 'M16 21H3v-2a5 5 0 0 1 5-5h3a5 5 0 0 1 5 5zM9.5 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7Zm8 3a4 4 0 0 1 4 4v3m-5-17a3.5 3.5 0 0 1 0 7',
  drive: 'M6 4h12l3 9v6H3v-6zm-3 9h18M7 16h1m3 0h1',
  star: 'm12 3 2.8 5.6 6.2 1-4.5 4.3 1 6.2-5.5-3-5.5 3 1-6.2L3 9.6l6.2-1Z',
  check: 'm4 12 5 5L20 6',
  folderPlus: 'M3 8V5h6l3 3h8v4M3 9v11h10m5-6v8m-4-4h8',
  sliders: 'M3 7h7m5 0h6M3 17h12m5 0h1M10 4h5v6h-5zm5 10h5v6h-5z',
  notes: 'M6 3h13v18H6zM3 7h5m-5 5h5m-5 5h5m3-10h5m-5 4h5',
  circleDown: 'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0ZM12 6v11m-4-4 4 4 4-4',
  refresh: 'M20 9a8 8 0 1 0 .2 6M20 4v5h-5',
  keyboard: 'M2 6h20v12H2zM6 10h1m4 0h1m4 0h1m-9 4h8',
  controls: 'M7 2h10a4.4 4.4 0 0 1 0 8.8H7A4.4 4.4 0 0 1 7 2Zm0 1.8a2.6 2.6 0 1 0 0 5.2 2.6 2.6 0 1 0 0-5.2ZM7 13.2h10a4.4 4.4 0 0 1 0 8.8H7a4.4 4.4 0 0 1 0-8.8Zm10 1.8a2.6 2.6 0 1 0 0 5.2 2.6 2.6 0 1 0 0-5.2Z',
  trash: 'M4 6h16M9 6V3h6v3m3 0-1 15H7L6 6m4 4v7m4-7v7'
}
</script>

<template>
  <svg class="fd-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor"
    stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
    <path :d="paths[name]" />
  </svg>
</template>
