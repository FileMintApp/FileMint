// FileDrawerGenieGeometry.swift, using top-left normalized coordinates for CSS/WebGL.
const ease = (start, end, value) => {
  const t = Math.min(1, Math.max(0, (value - start) / (end - start)))
  return (1 - Math.cos(Math.PI * t)) / 2
}

export const genieOpacity = progress => 1 - ease(.82, 1, progress)

export function genieMesh({ width, height }, { x, y }) {
  const horizontal = y === .5
  const corner = !horizontal && x !== .5
  const columns = horizontal ? 32 : corner ? 16 : 8
  const rows = horizontal ? 8 : corner ? 16 : 32
  const stride = columns + 1
  const landing = Math.min(1, 28 / Math.max(width, height))
  const uv = new Float32Array(stride * (rows + 1) * 2)
  const indices = []
  const outline = []

  for (let row = 0; row <= rows; row += 1) {
    for (let col = 0; col <= columns; col += 1) {
      const vertex = row * stride + col
      uv.set([col / columns, row / rows], vertex * 2)
      if (row < rows && col < columns) {
        indices.push(vertex, vertex + stride, vertex + 1, vertex + 1, vertex + stride, vertex + stride + 1)
      }
    }
  }
  for (let col = 0; col <= columns; col += 1) outline.push(col)
  for (let row = 1; row <= rows; row += 1) outline.push(row * stride + columns)
  for (let col = columns - 1; col >= 0; col -= 1) outline.push(rows * stride + col)
  for (let row = rows - 1; row > 0; row -= 1) outline.push(row * stride)

  function vertices(progress) {
    const squeeze = ease(0, .4, progress)
    const pull = (1 - landing) * ease(1 / 3, 1, progress)
    const taper = (1 - landing) * squeeze * (1 - ease(.74, 1, progress))
    const positive = (horizontal ? x : y) === 1
    const sections = Array.from({ length: (horizontal ? columns : rows) + 1 }, (_, index) => {
      const along = index / (horizontal ? columns : rows)
      const towardsEdge = positive ? along : 1 - along
      const shifted = towardsEdge + (1 - towardsEdge) * pull
      const body = ease(landing, 1, 1 - shifted)
      return {
        along: positive ? shifted : 1 - shifted,
        crossScale: 1 - (1 - landing) * squeeze * (1 - body)
      }
    })
    const result = new Float32Array(uv.length)
    for (let row = 0; row <= rows; row += 1) {
      const v = row / rows
      for (let col = 0; col <= columns; col += 1) {
        const u = col / columns
        const i = (row * stride + col) * 2
        if (corner) {
          // Keep the free half upright while pinching the attached end diagonally.
          const dx = x === 1 ? 1 - u : u
          const dy = y === 1 ? 1 - v : v
          const mix = .5 * taper * (1 - ease(0, .5, (dx + dy) / 2))
          const sx = (1 - pull) * (dx + (dy - dx) * mix)
          const sy = (1 - pull) * (dy + (dx - dy) * mix)
          result[i] = x === 1 ? 1 - sx : sx
          result[i + 1] = y === 1 ? 1 - sy : sy
        } else {
          const section = sections[horizontal ? col : row]
          const cross = .5 + ((horizontal ? v : u) - .5) * section.crossScale
          result[i] = horizontal ? section.along : cross
          result[i + 1] = horizontal ? cross : section.along
        }
      }
    }
    return result
  }

  return { uv, indices: new Uint16Array(indices), outline, vertices }
}

export function genieClip(mesh, positions) {
  const percent = value => (value * 100).toFixed(3) + '%'
  return 'polygon(' + mesh.outline.map(i => percent(positions[2 * i]) + ' ' + percent(positions[2 * i + 1])).join(',') + ')'
}

const vertexSource = `
  attribute vec2 a_position;
  attribute vec2 a_uv;
  varying vec2 v_uv;
  void main() {
    gl_Position = vec4(a_position.x * 2.0 - 1.0, 1.0 - a_position.y * 2.0, 0.0, 1.0);
    v_uv = a_uv;
  }
`
const fragmentSource = `
  precision mediump float;
  uniform sampler2D u_texture;
  varying vec2 v_uv;
  void main() {
    gl_FragColor = texture2D(u_texture, v_uv);
  }
`

export function createGenieRenderer(canvas) {
  const gl = canvas.getContext('webgl', { premultipliedAlpha: false })
  if (!gl || gl.isContextLost()) return null

  function compile(type, source) {
    const shader = gl.createShader(type)
    gl.shaderSource(shader, source)
    gl.compileShader(shader)
    return shader
  }

  const vertex = compile(gl.VERTEX_SHADER, vertexSource)
  const fragment = compile(gl.FRAGMENT_SHADER, fragmentSource)
  const program = gl.createProgram()
  gl.attachShader(program, vertex)
  gl.attachShader(program, fragment)
  gl.linkProgram(program)
  gl.deleteShader(vertex)
  gl.deleteShader(fragment)
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
    gl.deleteProgram(program)
    return null
  }
  gl.useProgram(program)

  const position = gl.createBuffer()
  const uv = gl.createBuffer()
  const indices = gl.createBuffer()
  const texture = gl.createTexture()
  const positionLocation = gl.getAttribLocation(program, 'a_position')
  const uvLocation = gl.getAttribLocation(program, 'a_uv')
  gl.clearColor(0, 0, 0, 0)

  return {
    prepare(mesh, image) {
      canvas.width = image.width
      canvas.height = image.height
      gl.viewport(0, 0, canvas.width, canvas.height)
      gl.bindTexture(gl.TEXTURE_2D, texture)
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE)
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE)
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR)
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR)
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, image)
      gl.bindBuffer(gl.ARRAY_BUFFER, uv)
      gl.bufferData(gl.ARRAY_BUFFER, mesh.uv, gl.STATIC_DRAW)
      gl.enableVertexAttribArray(uvLocation)
      gl.vertexAttribPointer(uvLocation, 2, gl.FLOAT, false, 0, 0)
      gl.bindBuffer(gl.ARRAY_BUFFER, position)
      gl.enableVertexAttribArray(positionLocation)
      gl.vertexAttribPointer(positionLocation, 2, gl.FLOAT, false, 0, 0)
      gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, indices)
      gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, mesh.indices, gl.STATIC_DRAW)
      return gl.getError() === gl.NO_ERROR
    },
    draw(positions, indexCount) {
      gl.clear(gl.COLOR_BUFFER_BIT)
      gl.bufferData(gl.ARRAY_BUFFER, positions, gl.DYNAMIC_DRAW)
      gl.drawElements(gl.TRIANGLES, indexCount, gl.UNSIGNED_SHORT, 0)
    },
    dispose() {
      for (const buffer of [position, uv, indices]) gl.deleteBuffer(buffer)
      gl.deleteTexture(texture)
      gl.deleteProgram(program)
    }
  }
}
