import { useRouter } from 'expo-router';
import * as Haptics from 'expo-haptics';
import { useEffect, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import Animated, {
  Easing,
  FadeIn,
  FadeOut,
  useSharedValue,
  withTiming,
} from 'react-native-reanimated';
import { ArrowRight, BookOpen, Brush } from 'lucide-react-native';
import { DiveScene, SURFACE_DEPTH } from '../components/DiveScene';
import { OnboardingFlow } from '../components/OnboardingFlow';
import { RideFlow } from '../components/RideFlow';
import { useReduceMotion } from '../hooks/useReduceMotion';
import { useWaveStore } from '../store/useWaveStore';
import { ocean } from '../theme/ocean';

// The whole experience lives on one screen over one persistent sea: onboarding,
// the calm surface (home), and the ride are layers that cross-fade. The canvas
// never remounts, so there is never a flash. depth 0 = sky, 1 = seabed.
export default function Home() {
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const reduceMotion = useReduceMotion();
  const hasOnboarded = useWaveStore((s) => s.hasOnboarded);
  const hasHydrated = useWaveStore((s) => s._hasHydrated);
  const setOnboarded = useWaveStore((s) => s.setOnboarded);

  const depth = useSharedValue(SURFACE_DEPTH);
  const surge = useSharedValue(0);
  const direction = useSharedValue(1);

  const [riding, setRiding] = useState(false);

  // Whenever we're resting on the surface (after onboarding, after a ride), rise
  // the sea gently back to the surface.
  useEffect(() => {
    if (hasHydrated && hasOnboarded && !riding) {
      surge.value = 0;
      depth.value = withTiming(SURFACE_DEPTH, { duration: 1600, easing: Easing.inOut(Easing.cubic) });
    }
  }, [hasHydrated, hasOnboarded, riding, depth, surge]);

  if (!hasHydrated) return null;

  const ride = () => {
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
    setRiding(true);
  };

  return (
    <View style={styles.root}>
      <DiveScene depth={depth} surge={surge} direction={direction} motion={reduceMotion ? 0.15 : 1} />

      {!hasOnboarded ? (
        <Animated.View key="ob" style={StyleSheet.absoluteFill} exiting={FadeOut.duration(400)}>
          <OnboardingFlow
            depth={depth}
            surge={surge}
            direction={direction}
            onSurface={() => setOnboarded(true)}
          />
        </Animated.View>
      ) : riding ? (
        <Animated.View
          key="ride"
          style={StyleSheet.absoluteFill}
          entering={FadeIn.duration(500)}
          exiting={FadeOut.duration(400)}
        >
          <RideFlow depth={depth} onDone={() => setRiding(false)} />
        </Animated.View>
      ) : (
        <Animated.View
          key="surface"
          style={StyleSheet.absoluteFill}
          entering={FadeIn.duration(500)}
          exiting={FadeOut.duration(400)}
        >
          <Pressable style={StyleSheet.absoluteFill} onPress={ride} />
          <View
            style={[styles.overlay, { paddingTop: insets.top + 16, paddingBottom: insets.bottom + 18 }]}
            pointerEvents="box-none"
          >
            <View style={styles.top} pointerEvents="box-none">
              <Text style={[styles.wordmark, styles.shadow]}>Surf</Text>
              <View style={styles.icons}>
                <Pressable onPress={() => router.push('/themes')} hitSlop={12}>
                  <Brush color={ocean.text} size={23} strokeWidth={2.2} />
                </Pressable>
                <Pressable onPress={() => router.push('/journal')} hitSlop={12}>
                  <BookOpen color={ocean.text} size={23} strokeWidth={2.2} />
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
              <Text style={[styles.aboutLink, styles.shadow]}>Why 90 seconds works</Text>
              <ArrowRight color={ocean.text} size={15} strokeWidth={2.2} />
            </Pressable>
          </View>
        </Animated.View>
      )}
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
  aboutWrap: { flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6 },
  aboutLink: { color: ocean.text, fontSize: 15, fontWeight: '600', opacity: 0.85 },
});
