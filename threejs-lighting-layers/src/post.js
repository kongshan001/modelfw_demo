// 自写后处理管线（不依赖 addons）：
// 场景 HDR RT → 半/四分之一分辨率深度 AO → 阈值 + 可分离高斯辉光
// → 合成（局部 AO、辉光、曝光、ACES、调色、暗角）→ FXAA-lite 到屏幕。
import * as THREE from 'three';

const FULLSCREEN_VERT = `
  varying vec2 vUv;
  void main() {
    vUv = uv;
    gl_Position = vec4( position.xy, 0.0, 1.0 );
  }`;

export class PostPipeline {
  constructor(renderer) {
    this.renderer = renderer;
    this.quality = 'high';
    this.width = 0;
    this.height = 0;
    this.passCount = 0;
    this.hdr = renderer.capabilities.isWebGL2 && renderer.extensions.has('EXT_color_buffer_float');

    this.quadScene = new THREE.Scene();
    this.quadCamera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 2);
    this.quadCamera.position.z = 1;
    this.quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), null);
    this.quad.frustumCulled = false;
    this.quadScene.add(this.quad);

    this.aoUniforms = {
      tDepth: { value: null },
      uNear: { value: 0.1 },
      uFar: { value: 200 },
      uRadius: { value: 0.55 },
      uTanHalf: { value: Math.tan((48 * Math.PI) / 360) },
      uAspect: { value: 16 / 9 },
    };
    this.aoMat = new THREE.ShaderMaterial({
      uniforms: this.aoUniforms,
      vertexShader: FULLSCREEN_VERT,
      fragmentShader: `
        uniform sampler2D tDepth;
        uniform float uNear, uFar, uRadius, uTanHalf, uAspect;
        varying vec2 vUv;
        float linearize( float d ) {
          return ( uNear * uFar ) / ( uFar - d * ( uFar - uNear ) );
        }
        float hash( vec2 p ) {
          return fract( sin( dot( p, vec2( 127.1, 311.7 ) ) ) * 43758.5453 );
        }
        void main() {
          float raw = texture2D( tDepth, vUv ).x;
          if ( raw >= 0.9999 ) { gl_FragColor = vec4( 1.0 ); return; }
          float z = linearize( raw );
          // 2×2 像素共享旋转角，降低高频噪点
          float ang = hash( floor( gl_FragCoord.xy * 0.5 ) ) * 6.2831853;
          float occl = 0.0;
          const int SAMPLES = 8;
          for ( int i = 0; i < SAMPLES; i++ ) {
            float fi = float( i ) + 0.5;
            float a = ang + fi * 2.39996323;
            float r = sqrt( fi / float( SAMPLES ) );
            vec2 off = vec2( cos( a ), sin( a ) ) * ( r * uRadius );
            vec2 suv = vUv + vec2( off.x / uAspect, off.y ) / ( 2.0 * uTanHalf * z );
            float sraw = texture2D( tDepth, suv ).x;
            if ( sraw < 0.9999 ) {
              float sz = linearize( sraw );
              float diff = z - sz;
              if ( diff > 0.035 ) {
                occl += clamp( ( diff - 0.035 ) / uRadius, 0.0, 1.0 ) * ( 1.0 - smoothstep( 0.62, 1.0, r ) );
              }
            }
          }
          occl /= float( SAMPLES );
          float ao = clamp( 1.0 - occl * 1.65, 0.0, 1.0 );
          ao = pow( ao, 1.25 );
          gl_FragColor = vec4( ao, ao, ao, 1.0 );
        }`,
      depthTest: false,
      depthWrite: false,
    });

    this.brightUniforms = {
      tScene: { value: null },
      uThreshold: { value: 0.82 },
    };
    this.brightMat = new THREE.ShaderMaterial({
      uniforms: this.brightUniforms,
      vertexShader: FULLSCREEN_VERT,
      fragmentShader: `
        uniform sampler2D tScene;
        uniform float uThreshold;
        varying vec2 vUv;
        void main() {
          vec3 c = texture2D( tScene, vUv ).rgb;
          float br = max( c.r, max( c.g, c.b ) );
          float knee = uThreshold * 0.5 + 0.0001;
          float soft = clamp( br - uThreshold + knee, 0.0, 2.0 * knee );
          soft = soft * soft / ( 4.0 * knee + 0.0001 );
          float contrib = max( soft, br - uThreshold ) / max( br, 0.0001 );
          gl_FragColor = vec4( c * contrib, 1.0 );
        }`,
      depthTest: false,
      depthWrite: false,
    });

    this.blurUniforms = {
      tDiffuse: { value: null },
      uDir: { value: new THREE.Vector2(1, 0) },
    };
    this.blurMat = new THREE.ShaderMaterial({
      uniforms: this.blurUniforms,
      vertexShader: FULLSCREEN_VERT,
      fragmentShader: `
        uniform sampler2D tDiffuse;
        uniform vec2 uDir;
        varying vec2 vUv;
        void main() {
          float w0 = 0.227027;
          float w1 = 0.1945946;
          float w2 = 0.1216216;
          float w3 = 0.054054;
          float w4 = 0.016216;
          vec3 sum = texture2D( tDiffuse, vUv ).rgb * w0;
          sum += ( texture2D( tDiffuse, vUv + uDir ) .rgb + texture2D( tDiffuse, vUv - uDir ).rgb ) * w1;
          sum += ( texture2D( tDiffuse, vUv + uDir * 2.0 ).rgb + texture2D( tDiffuse, vUv - uDir * 2.0 ).rgb ) * w2;
          sum += ( texture2D( tDiffuse, vUv + uDir * 3.0 ).rgb + texture2D( tDiffuse, vUv - uDir * 3.0 ).rgb ) * w3;
          sum += ( texture2D( tDiffuse, vUv + uDir * 4.0 ).rgb + texture2D( tDiffuse, vUv - uDir * 4.0 ).rgb ) * w4;
          gl_FragColor = vec4( sum, 1.0 );
        }`,
      depthTest: false,
      depthWrite: false,
    });

    this.compUniforms = {
      tScene: { value: null },
      tAO: { value: null },
      tBloom: { value: null },
      uAOOn: { value: 0 },
      uAOAmount: { value: 0.9 },
      uAOTexel: { value: new THREE.Vector2(1 / 640, 1 / 360) },
      uBloomOn: { value: 0 },
      uBloomStrength: { value: 0.6 },
      uExposure: { value: 1.0 },
      uToneOn: { value: 1 },
      uGradeOn: { value: 1 },
      uAspect: { value: 16 / 9 },
      uTime: { value: 0 },
    };
    this.compMat = new THREE.ShaderMaterial({
      uniforms: this.compUniforms,
      vertexShader: FULLSCREEN_VERT,
      fragmentShader: `
        uniform sampler2D tScene, tAO, tBloom;
        uniform float uAOOn, uAOAmount, uBloomOn, uBloomStrength;
        uniform float uExposure, uToneOn, uGradeOn, uAspect, uTime;
        uniform vec2 uAOTexel;
        varying vec2 vUv;

        vec3 aces( vec3 x ) {
          const float a = 2.51;
          const float b = 0.03;
          const float c = 2.43;
          const float d = 0.59;
          const float e = 0.14;
          return clamp( ( x * ( a * x + b ) ) / ( x * ( c * x + d ) + e ), 0.0, 1.0 );
        }
        vec3 toSRGB( vec3 c ) {
          return mix( c * 12.92, 1.055 * pow( c, vec3( 1.0 / 2.4 ) ) - 0.055, step( 0.0031308, c ) );
        }
        float luma( vec3 c ) {
          return dot( c, vec3( 0.299, 0.587, 0.114 ) );
        }
        float hash( vec2 p ) {
          return fract( sin( dot( p, vec2( 12.9898, 78.233 ) ) ) * 43758.5453 );
        }

        void main() {
          vec3 color = texture2D( tScene, vUv ).rgb;
          if ( uAOOn > 0.5 ) {
            float ao = texture2D( tAO, vUv ).r * 0.4;
            ao += texture2D( tAO, vUv + vec2( uAOTexel.x, 0.0 ) ).r * 0.15;
            ao += texture2D( tAO, vUv - vec2( uAOTexel.x, 0.0 ) ).r * 0.15;
            ao += texture2D( tAO, vUv + vec2( 0.0, uAOTexel.y ) ).r * 0.15;
            ao += texture2D( tAO, vUv - vec2( 0.0, uAOTexel.y ) ).r * 0.15;
            color *= mix( 1.0, ao, uAOAmount );
          }
          if ( uBloomOn > 0.5 ) {
            color += texture2D( tBloom, vUv ).rgb * uBloomStrength;
          }
          color *= uExposure;
          if ( uToneOn > 0.5 ) {
            color = aces( color );
            // ACES 拟合会抬起黑位；减掉一点黑位，保住暗部对比
            color = max( vec3( 0.0 ), ( color - 0.028 ) / ( 1.0 - 0.028 ) );
          } else {
            color = clamp( color, 0.0, 1.0 );
          }
          color = toSRGB( color );

          if ( uGradeOn > 0.5 ) {
            float l = luma( color );
            color = mix( vec3( l ), color, 0.94 );
            color += vec3( -0.014, 0.012, 0.030 ) * ( 1.0 - l );
            color += vec3( 0.034, 0.014, -0.018 ) * l;
            color = mix( vec3( 0.5 ), color, 1.10 );
            vec2 p = ( vUv - 0.5 ) * vec2( uAspect, 1.0 );
            float vig = smoothstep( 0.92, 0.32, length( p ) );
            color *= mix( 1.0, vig, 0.50 );
          }
          color += ( hash( vUv * 512.0 + uTime ) - 0.5 ) * 0.006;
          gl_FragColor = vec4( clamp( color, 0.0, 1.0 ), 1.0 );
        }`,
      depthTest: false,
      depthWrite: false,
    });

    this.fxaaUniforms = {
      tDiffuse: { value: null },
      uTexel: { value: new THREE.Vector2(1 / 1280, 1 / 720) },
    };
    this.fxaaMat = new THREE.ShaderMaterial({
      uniforms: this.fxaaUniforms,
      vertexShader: FULLSCREEN_VERT,
      fragmentShader: `
        uniform sampler2D tDiffuse;
        uniform vec2 uTexel;
        varying vec2 vUv;
        float luma( vec3 c ) { return dot( c, vec3( 0.299, 0.587, 0.114 ) ); }
        void main() {
          vec3 m = texture2D( tDiffuse, vUv ).rgb;
          vec3 n = texture2D( tDiffuse, vUv + vec2( 0.0, uTexel.y ) ).rgb;
          vec3 s = texture2D( tDiffuse, vUv - vec2( 0.0, uTexel.y ) ).rgb;
          vec3 e = texture2D( tDiffuse, vUv + vec2( uTexel.x, 0.0 ) ).rgb;
          vec3 w = texture2D( tDiffuse, vUv - vec2( uTexel.x, 0.0 ) ).rgb;
          float edge = abs( luma( n ) + luma( s ) + luma( e ) + luma( w ) - 4.0 * luma( m ) );
          float t = smoothstep( 0.055, 0.26, edge );
          vec3 blur = ( n + s + e + w ) * 0.25;
          gl_FragColor = vec4( mix( m, blur, t * 0.68 ), 1.0 );
        }`,
      depthTest: false,
      depthWrite: false,
    });

    this.allocate();
  }

  setQuality(quality) {
    if (this.quality === quality && this.sceneRT) return;
    this.quality = quality;
    this.allocate();
  }

  settings() {
    if (this.quality === 'low') return { aoScale: 4, bloomScale: 8, fxaa: false, aoAllowed: false };
    if (this.quality === 'medium') return { aoScale: 4, bloomScale: 4, fxaa: true, aoAllowed: true };
    return { aoScale: 2, bloomScale: 4, fxaa: true, aoAllowed: true };
  }

  disposeTargets() {
    for (const rt of [this.sceneRT, this.aoRT, this.bloomA, this.bloomB, this.compRT]) {
      if (rt) {
        if (rt.depthTexture) rt.depthTexture.dispose();
        rt.dispose();
      }
    }
    this.sceneRT = this.aoRT = this.bloomA = this.bloomB = this.compRT = null;
  }

  allocate() {
    const size = this.renderer.getDrawingBufferSize(new THREE.Vector2());
    const w = Math.max(2, Math.floor(size.x));
    const h = Math.max(2, Math.floor(size.y));
    if (w === this.width && h === this.height && this.sceneRT) return;
    this.width = w;
    this.height = h;
    this.disposeTargets();

    const cfg = this.settings();
    const floatType = this.hdr ? THREE.HalfFloatType : THREE.UnsignedByteType;
    const depthTexture = new THREE.DepthTexture(w, h, THREE.UnsignedIntType);
    depthTexture.minFilter = THREE.NearestFilter;
    depthTexture.magFilter = THREE.NearestFilter;

    this.sceneRT = new THREE.WebGLRenderTarget(w, h, {
      type: floatType,
      format: THREE.RGBAFormat,
      minFilter: THREE.LinearFilter,
      magFilter: THREE.LinearFilter,
      depthBuffer: true,
      stencilBuffer: false,
      depthTexture,
    });
    this.sceneRT.texture.colorSpace = THREE.LinearSRGBColorSpace;
    this.sceneRT.texture.generateMipmaps = false;

    this.aoRT = new THREE.WebGLRenderTarget(
      Math.max(2, Math.floor(w / cfg.aoScale)),
      Math.max(2, Math.floor(h / cfg.aoScale)),
      { type: THREE.UnsignedByteType, format: THREE.RGBAFormat, depthBuffer: false, stencilBuffer: false }
    );
    this.aoRT.texture.minFilter = THREE.LinearFilter;
    this.aoRT.texture.magFilter = THREE.LinearFilter;

    const bw = Math.max(2, Math.floor(w / cfg.bloomScale));
    const bh = Math.max(2, Math.floor(h / cfg.bloomScale));
    const bloomOpts = { type: floatType, format: THREE.RGBAFormat, depthBuffer: false, stencilBuffer: false };
    this.bloomA = new THREE.WebGLRenderTarget(bw, bh, bloomOpts);
    this.bloomB = new THREE.WebGLRenderTarget(bw, bh, bloomOpts);
    this.bloomA.texture.minFilter = THREE.LinearFilter;
    this.bloomA.texture.magFilter = THREE.LinearFilter;
    this.bloomB.texture.minFilter = THREE.LinearFilter;
    this.bloomB.texture.magFilter = THREE.LinearFilter;

    this.compRT = new THREE.WebGLRenderTarget(w, h, {
      type: THREE.UnsignedByteType,
      format: THREE.RGBAFormat,
      depthBuffer: false,
      stencilBuffer: false,
    });
    this.compRT.texture.minFilter = THREE.LinearFilter;
    this.compRT.texture.magFilter = THREE.LinearFilter;

    this.fxaaUniforms.uTexel.value.set(1 / w, 1 / h);
    this.compUniforms.uAspect.value = w / h;
    this.compUniforms.uAOTexel.value.set(1 / this.aoRT.width, 1 / this.aoRT.height);
    this.aoUniforms.uAspect.value = w / h;
  }

  setSize() {
    const size = this.renderer.getDrawingBufferSize(new THREE.Vector2());
    if (Math.floor(size.x) !== this.width || Math.floor(size.y) !== this.height) this.allocate();
  }

  renderQuad(material, target) {
    this.quad.material = material;
    this.renderer.setRenderTarget(target);
    this.renderer.clear(true, false, false);
    this.renderer.render(this.quadScene, this.quadCamera);
    this.passCount += 1;
  }

  render(scene, camera, layers, params) {
    this.passCount = 0;
    const r = this.renderer;
    const cfg = this.settings();

    r.setRenderTarget(this.sceneRT);
    r.clear();
    r.render(scene, camera);
    this.passCount += 1;
    this.sceneCalls = r.info.render.calls;
    this.sceneTriangles = r.info.render.triangles;
    this.scenePoints = r.info.render.points;
    this.sceneLines = r.info.render.lines;

    const aoOn = layers.ao && cfg.aoAllowed;
    if (aoOn) {
      this.aoUniforms.tDepth.value = this.sceneRT.depthTexture;
      this.aoUniforms.uNear.value = camera.near;
      this.aoUniforms.uFar.value = camera.far;
      this.aoUniforms.uRadius.value = params.aoRadius;
      this.aoUniforms.uTanHalf.value = Math.tan((camera.fov * Math.PI) / 360);
      this.renderQuad(this.aoMat, this.aoRT);
    }

    const bloomOn = layers.bloom;
    if (bloomOn) {
      this.brightUniforms.tScene.value = this.sceneRT.texture;
      this.renderQuad(this.brightMat, this.bloomA);
      let src = this.bloomA;
      let dst = this.bloomB;
      for (let i = 0; i < 2; i++) {
        this.blurUniforms.tDiffuse.value = src.texture;
        this.blurUniforms.uDir.value.set(1 / this.bloomA.width, 0);
        this.renderQuad(this.blurMat, dst);
        this.blurUniforms.tDiffuse.value = dst.texture;
        this.blurUniforms.uDir.value.set(0, 1 / this.bloomA.height);
        this.renderQuad(this.blurMat, src);
      }
    }

    this.compUniforms.tScene.value = this.sceneRT.texture;
    this.compUniforms.tAO.value = this.aoRT.texture;
    this.compUniforms.tBloom.value = this.bloomA.texture;
    this.compUniforms.uAOOn.value = aoOn ? 1 : 0;
    this.compUniforms.uBloomOn.value = bloomOn ? 1 : 0;
    this.compUniforms.uBloomStrength.value = params.bloomStrength;
    this.compUniforms.uExposure.value = params.exposure;
    this.compUniforms.uToneOn.value = layers.tonemap ? 1 : 0;
    this.compUniforms.uGradeOn.value = layers.grade ? 1 : 0;
    this.compUniforms.uAOAmount.value = params.aoAmount;
    this.compUniforms.uTime.value = params.time;

    if (cfg.fxaa) {
      this.renderQuad(this.compMat, this.compRT);
      this.fxaaUniforms.tDiffuse.value = this.compRT.texture;
      this.renderQuad(this.fxaaMat, null);
    } else {
      // 低质量：合成直接上屏，省掉 compRT 的写读与一次 pass
      this.renderQuad(this.compMat, null);
    }
    r.setRenderTarget(null);
  }
}
