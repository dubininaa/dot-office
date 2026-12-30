import * as T from './node_modules/three/build/three.module.js'

function panorama() {
  const c = document.createElement('canvas')
  c.width = 768
  c.height = 320
  const g = c.getContext('2d'),
    sky = g.createLinearGradient(0, 0, 0, 320)
  ;['#47589b', '#a586ce', '#fc9491', '#ffc18c'].forEach((v, i) => sky.addColorStop(i / 3, v))
  function rect(x, y, w, h, color) {
    g.fillStyle = color
    g.fillRect(x, y, w, h)
  }
  rect(0, 0, 768, 320, sky)
  for (let i = 1; i <= 55; i++)
    rect((i * 47) % 765, (i * 127) % 170, (i % 3) + 1, (i % 3) + 1, '#fff6d0')
  g.beginPath()
  g.arc(552, 115, 40, 0, Math.PI * 2)
  g.fillStyle = '#ffefb5'
  g.fill()
  for (let i = 0; i < 20; i++)
    rect((i * 109) % 768, 116 + ((i * 31) % 93), 25 + ((i * 9) % 89), 3, '#ffb4a1')
  for (let l = 0; l < 3; l++)
    for (let j = 0; j < 23; j++) {
      const x = j * 37 - l * 11,
        h = 42 + ((j * 97 + l * 31) % 89) + (2 - l) * 27,
        color = ['#9775a0', '#625e8e', '#364973'][l]
      rect(x, 320 - h, 35, h, color)
      rect(x + 6, 313 - h, 20, 7, color)
      if (j % 4 === 0) rect(x + 9, 287 - h, 2, 33, color)
      for (let k = 1; k < h / 11; k++)
        for (let p = 0; p < 3; p++)
          if ((k + j + p * 7) % 5 < 2) rect(x + 5 + p * 10, 320 - h + k * 11, 4, 6, '#ffd891')
    }
  const map = new T.CanvasTexture(c)
  map.colorSpace = T.SRGBColorSpace
  return map
}
const dark = 0x29233c,
  cream = 0xffedd1,
  maple = 0xffbd73,
  oak = 0xd77b47,
  wood = 0x8e4937
const palette = [0xef7548, 0xffbb56, 0x52a495, 0xffeed1, 0x536889, 0xee8d93]
export function house(stage, select) {
  const canvas = stage.querySelector('canvas'),
    layer = stage.querySelector('#labels')
  const renderer = new T.WebGLRenderer({ canvas, alpha: true, antialias: true })
  renderer.setPixelRatio(Math.min(2, devicePixelRatio))
  const scene = new T.Scene(),
    camera = new T.OrthographicCamera(-9, 9, 8, -8, 0.1, 180)
  const sun = new T.DirectionalLight(0xffead1, 2.1)
  sun.position.set(-5, 9, 7)
  scene.add(sun, new T.HemisphereLight(0xfff2e6, 0xdfa1bd, 1.9))
  const root = new T.Group()
  scene.add(root)
  const shapes = {
    box: new T.BoxGeometry(),
    ball: new T.SphereGeometry(0.5, 18, 14),
    cone: new T.ConeGeometry(0.5, 1, 18),
    tube: new T.CylinderGeometry(0.5, 0.5, 1, 16),
    ring: new T.TorusGeometry(0.45, 0.05, 8, 24),
    sky: new T.PlaneGeometry(),
  }
  const lit = new T.MeshStandardMaterial({ roughness: 0.82 }),
    glow = new T.MeshBasicMaterial(),
    sky = new T.MeshBasicMaterial({ map: panorama() })
  const labels = [],
    targets = [],
    batches = new Map(),
    moving = []
  let height = 10,
    width = 16,
    panX = 0,
    panY = 0,
    yaw = 0.155,
    pitch = 0.154,
    zoom = 1,
    dirty = true,
    last = 0
  const v = new T.Vector3(),
    pointer = new T.Vector2(),
    ray = new T.Raycaster()
  function group(parent, x, y, z, scale = 1) {
    const g = new T.Group()
    parent.add(g)
    g.position.set(x, y, z)
    g.scale.setScalar(scale)
    return g
  }
  function shape(k, p, x, y, z, w, h, d, c, bright = false, tilt = 0) {
    const obj = group(p, x, y, z)
    obj.scale.set(w, h, d)
    obj.rotation.z = tilt
    const key = k + (bright ? '+' : '')
    if (!batches.has(key)) batches.set(key, [])
    batches.get(key).push({ obj, c })
    return obj
  }
  const box = (...a) => shape('box', ...a),
    ball = (...a) => shape('ball', ...a),
    tube = (...a) => shape('tube', ...a)
  function label(p, x, y, z, txt, type, action, title) {
    const b = document.createElement('button')
    b.textContent = txt
    b.className = type
    b.title = title || txt
    b.onclick = () => select(action)
    layer.append(b)
    labels.push({ b, p: group(p, x, y, z) })
  }
  function plant(p, x, y, z, k) {
    const n = group(p, x, y, z, k)
    tube(n, 0, 0.24, 0, 0.49, 0.48, 0.49, 0xe56f4c)
    tube(n, 0, 0.46, 0, 0.56, 0.11, 0.56, maple)
    for (let j = 0; j < 7; j++) {
      const a = j * 2.4
      ball(
        n,
        0.22 * Math.sin(a),
        0.77 + 0.12 * (j % 3),
        0.2 * Math.cos(a),
        0.24,
        0.8,
        0.24,
        [0x57ae74, 0x297967, 0x98c85e][j % 3],
        false,
        -Math.sin(a) * 0.95,
      )
    }
  }
  function room(p, i) {
    const tint = [0x476c70, 0x805660, 0x62798c, 0x687a63, 0x546579][i % 5]
    box(p, 0, -0.2, 0, 7.15, 0.39, 5.1, 0x563647)
    box(p, 0, -0.05, 2.55, 7.15, 0.08, 0.08, maple, true)
    for (let j = 0; j < 10; j++)
      box(p, 0, 0, j * 0.5 - 2.25, 7.05, 0.05, 0.485, [0xc87c50, 0xd78f5a, 0xe19a64][j % 3])
    box(p, 0, 1.98, -2.46, 7.14, 4, 0.17, tint)
    box(p, 0, 0.48, -2.33, 7, 0.98, 0.12, wood)
    box(p, 0, 0.96, -2.23, 7, 0.1, 0.18, maple)
    box(p, 0, 3.98, -2.45, 7.2, 0.15, 0.25, wood)
    for (const s of [-1, 1]) {
      box(p, s * 3.5, 1.98, -2.34, 0.16, 4, 0.26, wood)
      box(p, s * 3.51, 0.59, 0, 0.11, 1.18, 4.9, wood)
      box(p, s * 3.51, 1.2, 0, 0.14, 0.08, 4.9, oak)
      box(p, 0, 2.22 + s * 1.25, -2.18, 4.58, 0.13, 0.26, oak)
    }
    shape('sky', p, 0, 2.22, -2.3, 4.42, 2.5, 1, 0xffffff)
    for (let j = -2; j <= 2; j++) box(p, j * 1.1, 2.24, -2.21, 0.074, 2.5, 0.1, wood)
    for (let j = -8; j <= 8; j++)
      ball(p, j * 0.26, 3.22 + j * j * 0.003, -2.05, 0.069, 0.104, 0.07, j % 3 ? 0xffdb83 : cream, true)
    box(p, 0, 0.04, 0.18, 6.32, 0.05, 3.72, [0x388b86, 0xb75354, 0x72779b, 0x9b694c, 0x498c74][i % 5])
    for (const s of [-1, 1]) box(p, 0, 0.074, 0.18 + s * 1.7, 6, 0.02, 0.034, cream)
    const shelf = group(p, -2.85, 0, -1.85)
    box(shelf, 0, 1.34, -0.16, 1.08, 2.68, 0.22, 0x603446)
    for (const s of [-1, 1]) box(shelf, s * 0.51, 1.34, 0, 0.08, 2.68, 0.58, wood)
    for (let j = 0; j < 5; j++) {
      box(shelf, 0, 0.1 + j * 0.64, 0, 1.13, 0.09, 0.63, oak)
      if (j < 4)
        for (let k = 0; k < 6; k++) {
          const h = 0.29 + (((k + 4 * j) * 23) % 21) / 100
          box(
            shelf,
            -0.37 + k * 0.145,
            0.15 + j * 0.64 + h / 2,
            0.12,
            0.124,
            h,
            0.32,
            palette[(k * 5 + j) % 6],
          )
          box(shelf, -0.37 + k * 0.145, 0.23 + j * 0.64, 0.285, 0.1, 0.022, 0.02, cream)
        }
    }
    plant(shelf, 0, 2.71, 0, 0.74)
    plant(p, 2.83, 0, -1.63, 1.16)
    tube(p, 2.94, 0.12, 0.78, 0.62, 0.12, 0.62, dark)
    tube(p, 2.94, 1.27, 0.78, 0.07, 2.32, 0.07, maple)
    tube(p, 2.94, 2.52, 0.78, 0.72, 0.56, 0.72, 0xffdb8a, true)
    tube(p, 2.94, 2.23, 0.78, 0.74, 0.06, 0.74, cream, true)
  }
  function character(p, i, chief) {
    const fur = [0xffaa53, 0xffefd7, 0xb17459, 0x9299bc, 0xffdbad, 0xe88963, 0xaed1bf, 0xf5c8d6][i]
    const shirt = chief
      ? 0xef6431
      : [0x3f918a, 0xff7c64, 0x5983cc, 0xf7b63d, 0xc57292, 0x639869, 0x526fa0, 0x9367be][i]
    ball(p, 0, 1.29, 0, 1, 1.15, 0.88, shirt)
    tube(p, 0, 1.68, 0, 0.91, 0.14, 0.91, cream)
    const n = group(p, 0, 2.12, 0.04)
    n.rotation.y = 0.14
    n.userData.head = i + 1
    if (chief) {
      ball(n, 0, 0, 0, 1.37, 1.47, 1.14, 0xff9430, true)
      for (let j = -1; j <= 1; j++)
        shape(
          'cone',
          n,
          0.34 * j,
          0.72 - 0.19 * Math.abs(j),
          0,
          0.68,
          0.99,
          0.6,
          0xff9430,
          true,
          j ? -0.43 * j : -0.2,
        )
      ball(n, 0, -0.31, 0.37, 0.84, 0.77, 0.44, 0xffc15c, true)
    } else ball(n, 0, 0, 0, 1.52, 1.29, 1.27, fur)
    for (const s of [-1, 1]) {
      if (!chief) {
        const long = [1, 4, 7].includes(i),
          cat = i === 0 || i === 3
        shape(
          cat ? 'cone' : 'ball',
          n,
          (long ? 0.31 : 0.48) * s,
          long ? 0.69 : 0.5,
          0,
          0.46,
          long ? 0.94 : 0.59,
          0.38,
          fur,
          false,
          -s * 0.25,
        )
        ball(
          n,
          (long ? 0.33 : 0.49) * s,
          long ? 0.71 : 0.51,
          0.14,
          0.23,
          long ? 0.69 : 0.3,
          0.11,
          0xf29890,
          false,
          -s * 0.25,
        )
        ball(n, 0.43 * s, -0.09, 0.515, 0.17, 0.09, 0.06, 0xff947f)
      }
      ball(n, 0.25 * s, 0.07, 0.585, 0.15, 0.2, 0.08, dark)
      ball(n, 0.25 * s - 0.025, 0.11, 0.626, 0.045, 0.054, 0.03, cream, true)
      if (!chief && (i === 2 || i === 3))
        shape('ring', n, s * 0.268, 0.055, 0.635, 0.48, 0.48, 0.48, dark)
      ball(p, s * 0.46, 1.3, 0.25, 0.34, 0.45, 0.65, shirt)
      ball(p, s * 0.46, 1.25, 0.56, 0.32, 0.29, 0.31, chief ? maple : fur)
    }
    if (!chief) ball(n, 0, -0.155, 0.57, 0.45, 0.3, 0.2, cream)
    ball(n, 0, -0.113, 0.675, 0.137, 0.09, 0.055, wood)
  }
  function station(p, e) {
    const tag = { type: 'person', id: e.id }
    const hit = new T.Mesh(shapes.box, lit)
    hit.visible = false
    hit.position.y = 1.48
    hit.scale.set(2.28, 3.05, 2.55)
    hit.userData = tag
    p.add(hit)
    targets.push(hit)
    ball(p, 0, 0.09, 0.26, 2.8, 0.08, 2.4, 0x543849)
    box(p, 0.36, 1.33, -0.77, 1.39, 1.72, 0.23, dark)
    box(p, 0.36, 0.83, -0.28, 1.4, 0.22, 1.15, 0x484966)
    character(group(p, 0.49, 0, -0.23), e.look % 8, e.id === 'chief')
    for (const s of [-1, 1]) box(p, 1.12 * s, 0.6, 1.04, 0.2, 1.1, 1, wood)
    box(p, 0, 1.16, 1, 2.72, 0.16, 1.31, oak)
    box(p, 0, 1.25, 1, 2.75, 0.06, 1.34, maple)
    box(p, -0.72, 1.48, 1.22, 0.13, 0.5, 0.13, dark)
    box(p, -0.72, 1.32, 1.22, 0.71, 0.08, 0.42, dark)
    box(p, -0.72, 1.92, 1.22, 1.39, 0.92, 0.16, dark)
    box(p, -0.72, 1.92, 1.31, 1.23, 0.77, 0.03, 0x415176)
    for (let j = 0; j < 4; j++)
      box(
        p,
        -0.92 + j * 0.05,
        2.13 - j * 0.135,
        1.335,
        0.53 + j * 0.11,
        0.05,
        0.02,
        [0xffb478, 0x7cead1, 0xadc2ed, 0xe9a4ce][j],
        true,
      )
    tube(p, 0.89, 1.47, 1.02, 0.36, 0.4, 0.36, cream)
    tube(p, 0.89, 1.68, 1.02, 0.3, 0.02, 0.3, wood)
    label(
      p,
      0.34,
      3.68,
      0,
      (e.urgent ? '❗ ' : '') + e.name,
      'person',
      tag,
      e.name + ' · ' + e.department,
    )
    if (e.badge) label(p, 0, 0.73, 1.96, e.badge.text, 'badge ' + e.badge.type, tag, e.badge.full)
  }
  function build(rooms) {
    for (const child of root.children) if (child.isInstancedMesh) child.dispose()
    root.clear()
    layer.replaceChildren()
    labels.length = targets.length = moving.length = 0
    batches.clear()
    const rows = Math.ceil(rooms.length / 2),
      odd = rooms.length % 2
    width = rooms.length > 1 ? 15.7 : 8.6
    height = rows * 4.65 + 1.5
    const model = group(root, 0, (-rows * 4.65) / 2 + 0.28, 0)
    rooms.forEach((r, i) => {
      const single = odd && i === 0,
        j = i + odd
      const p = group(model, single ? 0 : j % 2 ? 3.62 : -3.62, (rows - 1 - Math.floor(j / 2)) * 4.65, 0)
      room(p, i)
      label(p, 0, -0.13, 2.6, r.name, 'room', r.action)
      const gap = Math.min(2.88, 5.8 / r.people.length)
      r.people.forEach((e, k) =>
        station(group(p, (k - (r.people.length - 1) / 2) * gap, 0, 0.2, Math.min(0.95, gap / 2.88)), e),
      )
    })
    root.remove(model)
    model.updateMatrixWorld(true)
    root.add(model)
    for (const [key, items] of batches) {
      const geom = key.replace('+', ''),
        mesh = new T.InstancedMesh(
          shapes[geom],
          geom === 'sky' ? sky : key.endsWith('+') ? glow : lit,
          items.length,
        )
      items.forEach(({ obj, c }, i) => {
        mesh.setMatrixAt(i, obj.matrixWorld)
        mesh.setColorAt(i, new T.Color(c))
        if (obj.parent.userData.head) moving.push({ mesh, i, obj, head: obj.parent })
      })
      root.add(mesh)
    }
    model.visible = false
    dirty = true
  }
  function draw() {
    const w = stage.clientWidth,
      h = stage.clientHeight
    if (!w || !h) return
    const half = Math.max(height, (width * h) / w) / (2 * zoom)
    camera.top = half
    camera.bottom = -half
    camera.right = (half * w) / h
    camera.left = -camera.right
    camera.position.set(0, 0, 55)
    camera.updateProjectionMatrix()
    root.rotation.set(pitch, yaw, 0, 'YXZ')
    root.position.set((panX * 2 * half) / h, (-panY * 2 * half) / h, 0)
    renderer.render(scene, camera)
    const factor = Math.min(1.2, Math.max(0.7, h / (2 * half * 49)))
    for (const { b, p } of labels) {
      p.getWorldPosition(v).project(camera)
      b.style.transform =
        'translate(' +
        ((v.x + 1) * w) / 2 +
        'px,' +
        ((1 - v.y) * h) / 2 +
        'px) translate(-50%,-50%) scale(' +
        factor +
        ')'
    }
    document.querySelector('#reset').textContent = Math.round(zoom * 100) + '%'
    dirty = false
  }
  const reduce = matchMedia('(prefers-reduced-motion: reduce)')
  function frame(time) {
    requestAnimationFrame(frame)
    if (!stage.clientWidth || document.hidden) return
    if (dirty) draw()
    if (!reduce.matches && time - last > 70) {
      last = time
      for (const { mesh, i, obj, head } of moving) {
        head.rotation.z = 0.049 * Math.sin(time * 0.0015 + head.userData.head)
        head.position.y = 2.12 + 0.025 * Math.sin(time * 0.002 + head.userData.head)
        head.updateMatrix()
        // Keep head poses in model coordinates, separate from the camera rotation.
        const m = head.matrix.clone()
        for (let n = head.parent; n !== root; n = n.parent) m.premultiply(n.matrix)
        mesh.setMatrixAt(i, m.multiply(obj.matrix))
        mesh.instanceMatrix.needsUpdate = true
      }
      renderer.render(scene, camera)
    }
  }
  requestAnimationFrame(frame)
  new ResizeObserver(() => {
    renderer.setSize(stage.clientWidth || 1, stage.clientHeight || 1, false)
    dirty = true
  }).observe(stage)
  function magnify(x) {
    zoom = Math.min(4, Math.max(0.65, zoom * x))
    dirty = true
  }
  function reset() {
    zoom = 1
    panX = panY = 0
    yaw = 0.155
    pitch = 0.154
    dirty = true
  }
  document.querySelector('#reset').onclick = reset
  document.querySelector('#plus').onclick = () => magnify(1.2)
  document.querySelector('#minus').onclick = () => magnify(1 / 1.2)
  stage.onwheel = (e) => {
    e.preventDefault()
    magnify(Math.exp(-e.deltaY * 0.0015))
  }
  let drag
  canvas.onpointerdown = (e) => {
    drag = [e.clientX, e.clientY, yaw, pitch, panX, panY]
    canvas.setPointerCapture(e.pointerId)
  }
  function target(e) {
    const r = canvas.getBoundingClientRect()
    pointer.set(((e.clientX - r.left) * 2) / r.width - 1, 1 - ((e.clientY - r.top) * 2) / r.height)
    ray.setFromCamera(pointer, camera)
    return ray.intersectObjects(targets, false)[0]?.object.userData
  }
  canvas.onpointermove = (e) => {
    if (!drag) {
      canvas.style.cursor = target(e) ? 'pointer' : 'grab'
      return
    }
    const dx = e.clientX - drag[0],
      dy = e.clientY - drag[1]
    if (e.shiftKey || zoom > 1.1) {
      panX = drag[4] + dx
      panY = drag[5] + dy
    } else {
      yaw = Math.max(-0.68, Math.min(0.68, drag[2] + dx * 0.004))
      pitch = Math.max(0.02, Math.min(0.55, drag[3] + dy * 0.003))
    }
    dirty = true
  }
  canvas.onpointerup = (e) => {
    if (drag && Math.hypot(e.clientX - drag[0], e.clientY - drag[1]) < 5) {
      const t = target(e)
      if (t) select(t)
    }
    drag = null
  }
  canvas.onpointercancel = () => {
    drag = null
  }
  return { build, reset }
}
