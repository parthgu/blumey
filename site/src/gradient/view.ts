import { fieldSize, makeFlow, MIDDLE, type Flow, type Tuning } from "./flow";
import { colorTable, makePalette, smoothstep, TABLE_HEIGHT, TABLE_WIDTH } from "./palette";
import { fadeShader, fieldShader, finishShader, vertexShader } from "./shaders";
import { drawStill } from "./still";

interface Picture {
  texture: WebGLTexture;
  target: WebGLFramebuffer;
  width: number;
  height: number;
}

interface Program {
  program: WebGLProgram;
  at: (name: string) => WebGLUniformLocation | null;
}

/** No faster than about 60 frames a second, even on a 120 Hz screen. */
const SHORTEST_FRAME = 1000 / 60 - 4;

/**
 * A canvas filled with a moving gradient. A port of the app's GradientView: the
 * same picture at the same moment as a Mac showing the same seed.
 *
 * Without WebGL it draws one still frame for each seed instead.
 */
export class GradientView {
  /** False when only stills are possible. */
  readonly canMove: boolean;

  private gl: WebGL2RenderingContext | null;
  private programs!: { field: Program; fade: Program; finish: Program };
  private table: WebGLTexture | null = null;
  private current: Picture | null = null;
  private previous: Picture | null = null;
  private fade = { start: 0, length: 0 };

  private flow!: Flow;
  private tuning = MIDDLE;
  private request = 0;
  private lastFrame = 0;
  /** The moment drawn last, in seconds since 1970. While paused, it stays here. */
  private lastTime: number | null = null;
  /** Wall clock minus the browser's frame clock, in milliseconds. */
  private clock = 0;
  private stillTimer = 0;
  private isOnScreen = true;

  constructor(
    private canvas: HTMLCanvasElement,
    private seed: string,
    private paused: boolean,
    private onFirstFrame: () => void,
  ) {
    // A browser that would draw this slowly on the CPU is better off with a still.
    this.gl = canvas.getContext("webgl2", {
      alpha: false,
      antialias: false,
      depth: false,
      failIfMajorPerformanceCaveat: true,
      powerPreference: "low-power",
    });
    if (this.gl) this.setUp(this.gl);
    this.canMove = this.gl !== null;
    this.loadSeed();

    canvas.addEventListener("webglcontextlost", this.lost);
    canvas.addEventListener("webglcontextrestored", this.restored);
    document.addEventListener("visibilitychange", this.redraw);
    window.addEventListener("resize", this.redraw);
    this.redraw();
  }

  destroy() {
    cancelAnimationFrame(this.request);
    clearTimeout(this.stillTimer);
    this.canvas.removeEventListener("webglcontextlost", this.lost);
    this.canvas.removeEventListener("webglcontextrestored", this.restored);
    document.removeEventListener("visibilitychange", this.redraw);
    window.removeEventListener("resize", this.redraw);
  }

  setSeed(seed: string) {
    if (seed === this.seed) return;
    this.seed = seed;
    this.beginFade(600);
    this.loadSeed();
    this.redraw();
  }

  setPaused(paused: boolean) {
    this.paused = paused;
    this.redraw();
  }

  /** Nothing is drawn while the canvas is scrolled out of the window. */
  setOnScreen(isOnScreen: boolean) {
    this.isOnScreen = isOnScreen;
    if (isOnScreen) this.redraw();
  }

  setTuning(tuning: Tuning) {
    const isRecoloured = tuning.tone !== this.tuning.tone;
    this.tuning = tuning;
    if (isRecoloured) this.loadSeed();
    this.redraw();
  }

  /** What is on screen now, as an image file. */
  snapshot(): Promise<Blob | null> {
    // WebGL forgets a frame once it is shown, so draw it again to read it.
    if (this.gl) this.draw(performance.now());
    return new Promise((resolve) => this.canvas.toBlob(resolve));
  }

  private loadSeed() {
    const palette = makePalette(this.seed, this.tuning.tone);
    this.flow = makeFlow(this.seed, palette);
    const gl = this.gl;
    if (!gl) return;
    gl.bindTexture(gl.TEXTURE_2D, this.table);
    gl.texImage2D(
      gl.TEXTURE_2D, 0, gl.RGBA16F, TABLE_WIDTH, TABLE_HEIGHT, 0, gl.RGBA, gl.FLOAT, colorTable(palette),
    );
  }

  // When to draw

  private get isVisible() {
    return this.isOnScreen && !document.hidden;
  }

  /** Draws at least one frame, and goes on for as long as there is something to show. */
  private redraw = () => {
    if (this.gl) {
      this.lastFrame = 0;
      if (!this.request && this.isVisible) this.request = requestAnimationFrame(this.tick);
    } else {
      // Slow enough to wait for a pause in the typing.
      clearTimeout(this.stillTimer);
      this.stillTimer = window.setTimeout(this.drawStill, this.lastTime === null ? 0 : 150);
    }
  };

  private tick = (frame: number) => {
    this.request = 0;
    if (!this.gl || !this.isVisible) return;
    if (frame - this.lastFrame >= SHORTEST_FRAME) {
      this.lastFrame = frame;
      this.draw(frame);
    }
    if (!this.paused || this.previous) this.request = requestAnimationFrame(this.tick);
  };

  private lost = (event: Event) => {
    event.preventDefault();
    cancelAnimationFrame(this.request);
    this.request = 0;
  };

  private restored = () => {
    if (!this.gl) return;
    this.current = this.previous = null;
    this.setUp(this.gl);
    this.loadSeed();
    this.redraw();
  };

  // Drawing

  private draw(frame: number) {
    const gl = this.gl!;
    // Frame times are steadier than the clock, but stand still while a Mac sleeps.
    if (Math.abs(Date.now() - (frame + this.clock)) > 200) this.clock = Date.now() - frame;
    const now = ((frame + this.clock) / 1000) * this.tuning.speed + this.tuning.offset;
    const time = this.paused && this.lastTime !== null ? this.lastTime : now;
    // After any gap, such as a pause or a hidden tab, fade to the present.
    if (this.lastTime !== null && time - this.lastTime > 0.5 && !this.previous) this.beginFade(1200);
    const isFirst = this.lastTime === null;
    this.lastTime = time;

    // One pixel per CSS pixel. The picture is soft, so nobody can tell, and the
    // grain that would show it is a separate layer at full resolution.
    const { canvas } = this;
    const width = Math.max(1, canvas.clientWidth);
    const height = Math.max(1, canvas.clientHeight);
    if (canvas.width !== width || canvas.height !== height) {
      canvas.width = width;
      canvas.height = height;
    }
    const [fieldWidth, fieldHeight] = fieldSize(width, height);
    if (this.current?.width !== fieldWidth || this.current.height !== fieldHeight) {
      this.discard(this.current);
      this.current = this.makePicture(fieldWidth, fieldHeight);
    }
    const { current } = this;
    const { field, fade, finish } = this.programs;

    const u = this.flow(time, width, height, this.tuning.flow);
    this.fill(field, current, this.table);
    gl.uniformMatrix2fv(field.at("stretch"), false, u.stretch);
    gl.uniform4fv(field.at("boundaries"), u.boundaries);
    gl.uniform4fv(field.at("crispness"), u.crispness);
    gl.uniform3fv(field.at("fractions"), u.fractions);
    gl.uniform3iv(field.at("cells"), u.cells);
    gl.uniform2fv(field.at("extent"), u.extent);
    gl.uniform2fv(field.at("tilt"), u.tilt);
    gl.uniform1f(field.at("bands"), u.bands);
    gl.uniform1f(field.at("flow"), u.flow);
    gl.uniform1f(field.at("softness"), u.softness);
    gl.drawArrays(gl.TRIANGLES, 0, 3);

    if (this.previous) {
      const strength = 1 - smoothstep(0, this.fade.length, performance.now() - this.fade.start);
      if (strength > 0) {
        this.fill(fade, current, this.previous.texture);
        gl.uniform1f(fade.at("strength"), strength);
        gl.enable(gl.BLEND);
        gl.drawArrays(gl.TRIANGLES, 0, 3);
        gl.disable(gl.BLEND);
      } else {
        this.discard(this.previous);
        this.previous = null;
      }
    }

    this.fill(finish, null, current.texture);
    gl.uniform1f(finish.at("grain"), 0);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    if (isFirst) this.onFirstFrame();
  }

  private drawStill = () => {
    const context = this.canvas.getContext("2d");
    if (!context) return;
    const isFirst = this.lastTime === null;
    this.lastTime ??= Date.now() / 1000;
    const { clientWidth, clientHeight } = this.canvas;
    const scale = 480 / Math.max(clientWidth, clientHeight, 1);
    const width = Math.max(1, Math.round(clientWidth * scale));
    const height = Math.max(1, Math.round(clientHeight * scale));
    const rgb = drawStill(this.seed, this.lastTime, width, height);
    const image = new ImageData(width, height);
    for (let i = 0; i < width * height; i++) {
      for (let c = 0; c < 3; c++) image.data[4 * i + c] = rgb[3 * i + c] * 255 + Math.random() - 0.5;
      image.data[4 * i + 3] = 255;
    }
    this.canvas.width = width;
    this.canvas.height = height;
    context.putImageData(image, 0, 0);
    if (isFirst) this.onFirstFrame();
  };

  /**
   * Fades from whatever is on screen now to whatever is drawn next. Starting again
   * halfway through is fine, because the current picture already holds the mix.
   */
  private beginFade(length: number) {
    if (!this.current) return;
    this.discard(this.previous);
    this.previous = this.current;
    this.current = null;
    this.fade = { start: performance.now(), length };
  }

  /** Gets ready to cover a picture, or the canvas for null, reading from `source`. */
  private fill({ program, at }: Program, picture: Picture | null, source: WebGLTexture | null) {
    const gl = this.gl!;
    const { width, height } = picture ?? this.canvas;
    gl.useProgram(program);
    gl.bindFramebuffer(gl.FRAMEBUFFER, picture?.target ?? null);
    gl.viewport(0, 0, width, height);
    gl.uniform2f(at("size"), width, height);
    gl.bindTexture(gl.TEXTURE_2D, source);
  }

  // Resources

  private setUp(gl: WebGL2RenderingContext) {
    this.programs = {
      field: makeProgram(gl, fieldShader),
      fade: makeProgram(gl, fadeShader),
      finish: makeProgram(gl, finishShader),
    };
    this.table = this.makeTexture();
    gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);
  }

  private makeTexture() {
    const gl = this.gl!;
    const texture = gl.createTexture()!;
    gl.bindTexture(gl.TEXTURE_2D, texture);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    return texture;
  }

  private makePicture(width: number, height: number): Picture {
    const gl = this.gl!;
    const texture = this.makeTexture();
    // Ten bits a colour: always available, and enough once dithered.
    gl.texStorage2D(gl.TEXTURE_2D, 1, gl.RGB10_A2, width, height);
    const target = gl.createFramebuffer()!;
    gl.bindFramebuffer(gl.FRAMEBUFFER, target);
    gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, texture, 0);
    return { texture, target, width, height };
  }

  private discard(picture: Picture | null) {
    this.gl!.deleteTexture(picture?.texture ?? null);
    this.gl!.deleteFramebuffer(picture?.target ?? null);
  }
}

function makeProgram(gl: WebGL2RenderingContext, fragment: string): Program {
  const program = gl.createProgram()!;
  for (const [type, source] of [
    [gl.VERTEX_SHADER, vertexShader],
    [gl.FRAGMENT_SHADER, fragment],
  ] as const) {
    const shader = gl.createShader(type)!;
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    gl.attachShader(program, shader);
  }
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS) && !gl.isContextLost()) {
    throw new Error(gl.getProgramInfoLog(program) ?? "The gradient's shader did not compile");
  }
  const locations = new Map<string, WebGLUniformLocation | null>();
  return {
    program,
    at(name) {
      if (!locations.has(name)) locations.set(name, gl.getUniformLocation(program, name));
      return locations.get(name)!;
    },
  };
}
