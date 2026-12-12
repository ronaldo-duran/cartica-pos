<x-filament-panels::page>
    <style>
        .fp { display: flex; flex-wrap: wrap; gap: 1rem; align-items: flex-start; }
        .fp-bar { display: flex; flex-wrap: wrap; gap: .5rem; align-items: center; margin-bottom: .75rem; }
        .fp-btn { border: 1px solid #8886; border-radius: .5rem; padding: .35rem .75rem; background: transparent; cursor: pointer; font-size: .875rem; }
        .fp-btn[aria-pressed="true"], .fp-primary { background: #c0392b; color: #fff; border-color: #c0392b; }
        .fp-input { border: 1px solid #8886; border-radius: .4rem; padding: .25rem .5rem; background: transparent; width: 6rem; }
        .fp-canvas { position: relative; touch-action: none; user-select: none; border: 1px solid #8888; border-radius: .5rem; overflow: hidden;
            background-image: linear-gradient(#8882 1px, transparent 1px), linear-gradient(90deg, #8882 1px, transparent 1px); }
        .fp-item { position: absolute; display: flex; align-items: center; justify-content: center; text-align: center; font-size: .75rem; line-height: 1.1; cursor: move; box-sizing: border-box; }
        .fp-table { background: #2e86de33; border: 2px solid #2e86de; border-radius: .35rem; font-weight: 600; }
        .fp-table.round { border-radius: 50%; }
        .fp-table.off { opacity: .4; border-style: dashed; }
        .fp-el { background: #8884; border: 1px solid #888; color: inherit; }
        .fp-el.wall { background: #555; color: #fff; }
        .fp-el.door { background: #f39c1233; border-color: #f39c12; }
        .fp-el.plant { background: #27ae6033; border-color: #27ae60; border-radius: 50%; }
        .fp-sel { outline: 3px solid #c0392b; outline-offset: 1px; }
        .fp-handle { position: absolute; right: -6px; bottom: -6px; width: 12px; height: 12px; background: #c0392b; border-radius: 3px; cursor: nwse-resize; }
        .fp-side { min-width: 14rem; display: grid; gap: .5rem; }
        .fp-side label { display: grid; gap: .15rem; font-size: .8rem; }
        .fp-hint { font-size: .8rem; opacity: .75; }
    </style>

    <script>
        window.floorEditor = function (areas, maxSide) {
            return {
                areas: areas,
                current: 0,
                selected: null,
                newKind: 'wall',
                maxSide: maxSide,
                cell: 28,
                drag: null,
                kinds: @js($kinds),
                get area() { return this.areas[this.current] ?? null; },
                get item() { return this.selected && this.area ? this.area[this.selected.type][this.selected.index] ?? null : null; },
                init() {
                    this.fit();
                    window.addEventListener('resize', () => this.fit());
                    window.addEventListener('pointermove', (e) => this.move(e));
                    window.addEventListener('pointerup', () => { this.drag = null; });
                },
                load(areas) { this.areas = areas; this.current = Math.min(this.current, Math.max(0, areas.length - 1)); this.selected = null; },
                fit() { this.cell = window.innerWidth < 640 ? 16 : 28; },
                box(o) { return `left:${o.x * this.cell}px;top:${o.y * this.cell}px;width:${o.width * this.cell}px;height:${o.height * this.cell}px`; },
                isSel(type, i) { return this.selected && this.selected.type === type && this.selected.index === i; },
                addArea() {
                    this.areas.push({ id: null, name: 'Salon ' + (this.areas.length + 1), width: 20, height: 14, tables: [], elements: [] });
                    this.current = this.areas.length - 1;
                    this.selected = null;
                },
                removeArea() {
                    if (!confirm('¿Borrar este salon con sus mesas?')) return;
                    this.areas.splice(this.current, 1);
                    this.current = 0;
                    this.selected = null;
                },
                nextName() {
                    const names = new Set(this.areas.flatMap(a => a.tables.map(t => String(t.name).toLowerCase())));
                    let n = 1;
                    while (names.has(String(n))) n++;
                    return String(n);
                },
                free(w, h) {
                    for (let y = 0; y + h <= this.area.height; y++) {
                        for (let x = 0; x + w <= this.area.width; x++) {
                            const hit = [...this.area.tables, ...this.area.elements].some(o => x < o.x + o.width && o.x < x + w && y < o.y + o.height && o.y < y + h);
                            if (!hit) return { x, y };
                        }
                    }
                    return { x: 0, y: 0 };
                },
                addTable() {
                    this.area.tables.push({ id: null, name: this.nextName(), seats: 4, shape: 'square', ...this.free(2, 2), width: 2, height: 2, is_active: true });
                    this.selected = { type: 'tables', index: this.area.tables.length - 1 };
                },
                addElement() {
                    const size = this.newKind === 'wall' ? [6, 1] : (this.newKind === 'bar' ? [6, 2] : [2, 2]);
                    this.area.elements.push({ id: null, kind: this.newKind, label: null, ...this.free(size[0], size[1]), width: size[0], height: size[1] });
                    this.selected = { type: 'elements', index: this.area.elements.length - 1 };
                },
                remove() {
                    this.area[this.selected.type].splice(this.selected.index, 1);
                    this.selected = null;
                },
                start(e, type, index, mode) {
                    this.selected = { type, index };
                    const o = this.area[type][index];
                    this.drag = { mode, o, sx: e.clientX, sy: e.clientY, x: o.x, y: o.y, w: o.width, h: o.height };
                },
                move(e) {
                    if (!this.drag) return;
                    const d = this.drag, dx = Math.round((e.clientX - d.sx) / this.cell), dy = Math.round((e.clientY - d.sy) / this.cell);
                    if (d.mode === 'move') {
                        d.o.x = Math.max(0, Math.min(this.area.width - d.o.width, d.x + dx));
                        d.o.y = Math.max(0, Math.min(this.area.height - d.o.height, d.y + dy));
                    } else {
                        d.o.width = Math.max(1, Math.min(this.area.width - d.o.x, d.w + dx));
                        d.o.height = Math.max(1, Math.min(this.area.height - d.o.y, d.h + dy));
                    }
                },
            };
        };
    </script>

    <div wire:ignore x-data="floorEditor(@js($this->plan['areas']), {{ $maxSide }})" x-on:floor-saved.window="load($event.detail.layout.areas)">
        <div class="fp-bar">
            <template x-for="(area, i) in areas" :key="i">
                <button type="button" class="fp-btn" :aria-pressed="i === current" x-on:click="current = i; selected = null" x-text="area.name"></button>
            </template>
            <button type="button" class="fp-btn" x-on:click="addArea()" data-test="add-area">+ Salon</button>
            <span style="flex:1"></span>
            <button type="button" class="fp-btn fp-primary" x-on:click="$wire.save({ areas: JSON.parse(JSON.stringify(areas)) })" data-test="save">Guardar plano</button>
        </div>

        <template x-if="areas.length === 0">
            <p class="fp-hint">Todavia no hay salones. Crea uno con "+ Salon" y agrega tus mesas. Mientras no haya plano, la caja pide el numero de la mesa.</p>
        </template>

        <template x-if="area">
            <div>
                <div class="fp-bar">
                    <label>Nombre <input class="fp-input" style="width:10rem" x-model="area.name" maxlength="60"></label>
                    <label>Ancho <input class="fp-input" type="number" min="4" :max="maxSide" x-model.number="area.width"></label>
                    <label>Alto <input class="fp-input" type="number" min="4" :max="maxSide" x-model.number="area.height"></label>
                    <button type="button" class="fp-btn" x-on:click="addTable()" data-test="add-table">+ Mesa</button>
                    <select class="fp-input" style="width:8rem" x-model="newKind">
                        @foreach ($kinds as $value => $label)
                            <option value="{{ $value }}">{{ $label }}</option>
                        @endforeach
                    </select>
                    <button type="button" class="fp-btn" x-on:click="addElement()">+ Elemento</button>
                    <button type="button" class="fp-btn" x-on:click="removeArea()" x-show="areas.length > 0">Borrar salon</button>
                </div>

                <div class="fp">
                    <div class="fp-canvas" x-ref="canvas"
                         :style="`width:${area.width * cell}px;height:${area.height * cell}px;background-size:${cell}px ${cell}px`"
                         x-on:pointerdown.self="selected = null">
                        <template x-for="(el, i) in area.elements" :key="'e' + i">
                            <div class="fp-item fp-el" :class="[el.kind, isSel('elements', i) && 'fp-sel']"
                                 :style="box(el)" x-on:pointerdown.stop="start($event, 'elements', i, 'move')">
                                <span x-text="el.label || kinds[el.kind]"></span>
                                <div class="fp-handle" x-show="isSel('elements', i)" x-on:pointerdown.stop="start($event, 'elements', i, 'resize')"></div>
                            </div>
                        </template>
                        <template x-for="(t, i) in area.tables" :key="'t' + i">
                            <div class="fp-item fp-table" :class="[t.shape, !t.is_active && 'off', isSel('tables', i) && 'fp-sel']"
                                 :style="box(t)" x-on:pointerdown.stop="start($event, 'tables', i, 'move')">
                                <span x-text="t.name"></span>
                                <div class="fp-handle" x-show="isSel('tables', i)" x-on:pointerdown.stop="start($event, 'tables', i, 'resize')"></div>
                            </div>
                        </template>
                    </div>

                    <div class="fp-side">
                        <template x-if="item && selected.type === 'tables'">
                            <div class="fp-side">
                                <strong>Mesa</strong>
                                <label>Nombre <input class="fp-input" style="width:100%" x-model="item.name" maxlength="20"></label>
                                <label>Puestos <input class="fp-input" type="number" min="1" max="40" x-model.number="item.seats"></label>
                                <label>Forma
                                    <select class="fp-input" style="width:100%" x-model="item.shape">
                                        @foreach ($shapes as $value => $label)
                                            <option value="{{ $value }}">{{ $label }}</option>
                                        @endforeach
                                    </select>
                                </label>
                                <label style="display:flex;gap:.5rem;align-items:center"><input type="checkbox" x-model="item.is_active"> Activa</label>
                                <button type="button" class="fp-btn" x-on:click="remove()">Quitar mesa</button>
                            </div>
                        </template>
                        <template x-if="item && selected.type === 'elements'">
                            <div class="fp-side">
                                <strong x-text="kinds[item.kind]"></strong>
                                <label>Texto <input class="fp-input" style="width:100%" x-model="item.label" maxlength="30"></label>
                                <button type="button" class="fp-btn" x-on:click="remove()">Quitar</button>
                            </div>
                        </template>
                        <p class="fp-hint" x-show="!item">Arrastra para mover. Toca una figura para cambiarla y usa la esquina roja para el tamano. Cada cuadro es una celda.</p>
                    </div>
                </div>
            </div>
        </template>
    </div>

</x-filament-panels::page>
