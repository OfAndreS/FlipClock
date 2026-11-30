import type { CapacitorConfig } from '@capacitor/cli';

const config: CapacitorConfig = {
  appId: 'com.andre.flipclock',
  appName: 'FlipClock',
  webDir: 'dist',
  backgroundColor: '#0d1018',
  android: {
    backgroundColor: '#0d1018',
    allowMixedContent: false,
    captureInput: true,
    webContentsDebuggingEnabled: false,
  },
  plugins: {
    StatusBar: {
      style: 'DARK',
      backgroundColor: '#0d1018',
      overlaysWebView: false,
    },
    LocalNotifications: {
      iconColor: '#84c6ff',
    },
  },
};

export default config;
