import { Stack } from 'expo-router';
import { StatusBar } from 'expo-status-bar';
import * as SplashScreen from 'expo-splash-screen';
import { useEffect } from 'react';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import { configurePurchases } from '../lib/purchases';
import { initSound } from '../lib/sound';
import { ocean } from '../theme/ocean';

SplashScreen.preventAutoHideAsync();

export default function RootLayout() {
  useEffect(() => {
    SplashScreen.hideAsync();
    // Fire and forget: sets up the tip jar and restores Supporter status. Never
    // blocks the UI, and the app is fully usable if it fails.
    configurePurchases();
    // Prepare the ocean ambience players (no-op on builds without expo-audio).
    initSound();
  }, []);

  return (
    <SafeAreaProvider>
      <StatusBar style="light" />
      <Stack
        screenOptions={{
          headerShown: false,
          contentStyle: { backgroundColor: ocean.bg },
          animation: 'fade',
        }}
      >
        <Stack.Screen name="index" />
        <Stack.Screen name="themes" />
      </Stack>
    </SafeAreaProvider>
  );
}
