import { Redirect, useFocusEffect, useRouter } from 'expo-router';
import * as Haptics from 'expo-haptics';
import { useCallback } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { Easing, withTiming } from 'react-native-reanimated';
import { DiveScene, SURFACE_DEPTH } from '../components/DiveScene';
import { useReduceMotion } from '../hooks/useReduceMotion';
import { seaDepth, seaDirection, seaSurge } from '../lib/sea';
import { useWaveStore } from '../store/useWaveStore';
import { ocean } from '../theme/ocean';

export default function Home() {
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const reduceMotion = useReduceMotion();
  const hasOnboarded = useWaveStore((s) => s.hasOnboarded);
  const hasHydrated = useWaveStore((s) => s._hasHydrated);
  const setOnboarded = useWaveStore((s) => s.setOnboarded);

  // On focus (app start, or surfacing after a ride), rise back to the surface.
  useFocusEffect(
    useCallback(() => {
      seaSurge.value = 0;
      seaDepth.value = withTiming(SURFACE_DEPTH, {
        duration: 1600,
        easing: Easing.inOut(Easing.cubic),
      });
    }, []),
  );

  if (!hasHydrated) return null;
  if (!hasOnboarded) return <Redirect href="/onboarding" />;

  const ride = () => {
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
    router.push('/wave');
  };

  return (
    <View style={styles.root}>
      <DiveScene
        depth={seaDepth}
        surge={seaSurge}
        direction={seaDirection}
        motion={reduceMotion ? 0.15 : 1}
      />

      <Pressable style={StyleSheet.absoluteFill} onPress={ride} />

      <View
        style={[styles.overlay, { paddingTop: insets.top + 16, paddingBottom: insets.bottom + 18 }]}
        pointerEvents="box-none"
      >
        <View style={styles.top} pointerEvents="box-none">
          <Text style={[styles.wordmark, styles.shadow]}>Surf</Text>
          <View style={styles.icons}>
            <Pressable onPress={() => router.push('/themes')} hitSlop={12}>
              <Text style={styles.icon}>🖌</Text>
            </Pressable>
            <Pressable onPress={() => router.push('/journal')} hitSlop={12}>
              <Text style={styles.icon}>📖</Text>
            </Pressable>
          </View>
        </View>

        {__DEV__ && (
          <Pressable onPress={() => setOnboarded(false)} hitSlop={8} style={styles.devWrap}>
            <Text style={styles.devLink}>↺ onboarding</Text>
          </Pressable>
        )}

        <View style={styles.center} pointerEvents="none">
          <Text style={[styles.inviteBig, styles.shadow]}>Ride a wave</Text>
          <Text style={[styles.inviteSub, styles.shadow]}>tap anywhere · 90 seconds</Text>
        </View>

        <Pressable onPress={() => router.push('/about')} hitSlop={10} style={styles.aboutWrap}>
          <Text style={[styles.aboutLink, styles.shadow]}>Why 90 seconds works &rarr;</Text>
        </Pressable>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: ocean.bg },
  overlay: { flex: 1, paddingHorizontal: 28 },
  shadow: { textShadowColor: 'rgba(0,0,0,0.5)', textShadowRadius: 12, textShadowOffset: { width: 0, height: 1 } },
  top: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' },
  wordmark: { color: ocean.text, fontSize: 26, fontWeight: '800', letterSpacing: -0.5 },
  icons: { flexDirection: 'row', alignItems: 'center', gap: 20 },
  icon: { fontSize: 22 },
  devWrap: { marginTop: 8 },
  devLink: { color: ocean.urge, fontSize: 12, fontWeight: '700' },
  center: { flex: 1, justifyContent: 'center', alignItems: 'center' },
  inviteBig: { color: ocean.text, fontSize: 36, fontWeight: '800', letterSpacing: -0.5 },
  inviteSub: { color: ocean.text, fontSize: 15, fontWeight: '600', marginTop: 8, opacity: 0.85 },
  aboutWrap: { alignItems: 'center' },
  aboutLink: { color: ocean.text, fontSize: 15, fontWeight: '600', opacity: 0.85 },
});
