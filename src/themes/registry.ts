import React from 'react';
import { ThemeRenderProps } from '../types/app';
import { LiquidGlassTheme } from './liquid-glass/LiquidGlassTheme';

export interface ThemeDefinition {
  id: string;
  name: string;
  Component: React.FC<ThemeRenderProps>;
}

export const THEME_REGISTRY: ThemeDefinition[] = [
  {
    id: 'liquid-glass',
    name: 'Liquid Glass',
    Component: LiquidGlassTheme,
  },
];

export function resolveTheme(themeId: string): ThemeDefinition {
  return THEME_REGISTRY.find((t) => t.id === themeId) ?? THEME_REGISTRY[0];
}
