import { Color, SRGBColorSpace } from 'three';

const clamp01 = (v) => Math.min(1, Math.max(0, v));

export function shade(hex, deltaL = 0, deltaS = 0, deltaH = 0) {
  const c = new Color(hex);
  const hsl = { h: 0, s: 0, l: 0 };
  c.getHSL(hsl, SRGBColorSpace);
  c.setHSL(
    ((hsl.h + deltaH) % 1 + 1) % 1,
    clamp01(hsl.s + deltaS),
    clamp01(hsl.l + deltaL),
    SRGBColorSpace
  );
  return `#${c.getHexString(SRGBColorSpace)}`;
}

export function mixHex(a, b, t) {
  const ca = new Color(a);
  const cb = new Color(b);
  ca.lerp(cb, clamp01(t));
  return `#${ca.getHexString(SRGBColorSpace)}`;
}

export function leafPalette(base) {
  return [
    shade(base, -0.075, 0.02, -0.008),
    base,
    shade(base, 0.075, -0.015, 0.006),
  ];
}

export function flowerPalette(base) {
  return [base, shade(base, 0.08), shade(base, -0.09, 0.02)];
}

export function mossTone(base) {
  return mixHex(shade(base, -0.1, 0.06, -0.04), '#96a34e', 0.35);
}

export const PALETTES = {
  leaves: [
    '#6f9e4c', '#7fae5a', '#5d8e46', '#9bb35b', '#a9bf6e',
    '#be7b45', '#c46f4a', '#8a9f5a', '#5f8f6a', '#d0a24c',
    '#88a878', '#4f7d3a',
  ],
  flowers: [
    '#f3e7d0', '#f2a7c3', '#9fa8e8', '#e8c95e', '#e28b74',
    '#c7a0e0', '#efe0a0', '#e8b4d4', '#f5f0e2', '#d7c7f0',
  ],
  rocks: ['#7d817a', '#8f8878', '#6f756d', '#9aa0a2', '#8a6f58', '#a49884'],
  barks: ['#5b4636', '#4a3a32', '#5c5244', '#6b5943', '#514236', '#75604a'],
};
