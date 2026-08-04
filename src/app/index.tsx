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
import { ArrowDown, BookOpen, Brush, Settings } from 'lucide-react-native';
import { AboutFlow } from '../components/AboutFlow';
import { DiveScene, SURFACE_DEPTH } from '../components/DiveScene';
import { OnboardingFlow } from '../components/OnboardingFlow';
import { RideFlow } from '../components/RideFlow';
import { Wordmark } from '../components/Wordmark';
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
  // Breath filaments during the ride (see DiveScene.BreathStreak).
  const breathT = useSharedValue(0);
  const breathDir = useSharedValue(1);
  const breathAmp = useSharedValue(0);
  // The living reef: one item per ridden wave; `sprout` grows the newest one
  // during the reveal ceremony.
  const reefCount = useWaveStore((s) => s.entries.length);
  const sprout = useSharedValue(0);

  // What sits on top of the sea right now: the calm surface, a ride, or the
  // science deep-dive. All are layers over the same canvas.
  const [mode, setMode] = useState<'surface' | 'ride' | 'about'>('surface');

  // Whenever we come back to rest on the surface (after onboarding, a ride, or
  // the deep-dive), rise the sea gently back up.
  useEffect(() => {
    if (hasHydrated && hasOnboarded && mode === 'surface') {
      surge.value = 0;
      breathAmp.value = 0;
      sprout.value = 0;
      depth.value = withTiming(SURFACE_DEPTH, { duration: 1600, easing: Easing.inOut(Easing.cubic) });
    }
  }, [hasHydrated, hasOnboarded, mode, depth, surge, breathAmp, sprout]);

  if (!hasHydrated) return null;

  const ride = () => {
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
    setMode('ride');
  };

  return (
    <View style={styles.root}>
      <DiveScene
        depth={depth}
        surge={surge}
        direction={direction}
        motion={reduceMotion ? 0.15 : 1}
        breathT={breathT}
        breathDir={breathDir}
        breathAmp={breathAmp}
        reefCount={reefCount}
        sprout={sprout}
      />

      {!hasOnboarded ? (
        <Animated.View key="ob" style={StyleSheet.absoluteFill} exiting={FadeOut.duration(400)}>
          <OnboardingFlow
            depth={depth}
            surge={surge}
            direction={direction}
            onSurface={() => setOnboarded(true)}
          />
        </Animated.View>
      ) : mode === 'ride' ? (
        <Animated.View
          key="ride"
          style={StyleSheet.absoluteFill}
          entering={FadeIn.duration(500)}
          exiting={FadeOut.duration(400)}
        >
          <RideFlow
            depth={depth}
            breathT={breathT}
            breathDir={breathDir}
            breathAmp={breathAmp}
            sprout={sprout}
            onDone={() => setMode('surface')}
          />
        </Animated.View>
      ) : mode === 'about' ? (
        <Animated.View
          key="about"
          style={StyleSheet.absoluteFill}
          entering={FadeIn.duration(500)}
          exiting={FadeOut.duration(400)}
        >
          <AboutFlow depth={depth} onClose={() => setMode('surface')} />
        </Animated.View>
      ) : (
        <Animated.View
          key="surface"
          style={StyleSheet.absoluteFill}
          entering={FadeIn.duration(500)}
          exiting={FadeOut.duration(400)}
        >
          <Pressable style={StyleSheet.absoluteFill} onPress={ride} />
          <Wordmark />
          <View
            style={[styles.overlay, { paddingTop: insets.top + 16, paddingBottom: insets.bottom + 18 }]}
            pointerEvents="box-none"
          >
            <View style={styles.top} pointerEvents="box-none">
              <View style={styles.icons}>
                <Pressable onPress={() => router.push('/themes')} hitSlop={12}>
                  <Brush color={ocean.text} size={23} strokeWidth={2.2} />
                </Pressable>
                <Pressable onPress={() => router.push('/journal')} hitSlop={12}>
                  <BookOpen color={ocean.text} size={23} strokeWidth={2.2} />
                </Pressable>
                <Pressable onPress={() => router.push('/settings')} hitSlop={12}>
                  <Settings color={ocean.text} size={23} strokeWidth={2.2} />
                </Pressable>
              </View>
            </View>

            <View style={styles.center} pointerEvents="none">
              <Text style={[styles.inviteBig, styles.shadow]}>Ride a wave</Text>
              <Text style={[styles.inviteSub, styles.shadow]}>tap anywhere · 90 seconds</Text>
            </View>

            <Pressable
              onPress={() => {
                Haptics.selectionAsync();
                setMode('about');
              }}
              hitSlop={10}
              style={styles.aboutWrap}
            >
              <Text style={[styles.aboutLink, styles.shadow]}>Why 90 seconds works</Text>
              <ArrowDown color={ocean.text} size={15} strokeWidth={2.2} />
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
  top: { flexDirection: 'row', justifyContent: 'flex-end', alignItems: 'center' },
  icons: { flexDirection: 'row', alignItems: 'center', gap: 20 },
  center: { flex: 1, justifyContent: 'center', alignItems: 'center' },
  inviteBig: { color: ocean.text, fontSize: 36, fontWeight: '800', letterSpacing: -0.5 },
  inviteSub: { color: ocean.text, fontSize: 15, fontWeight: '600', marginTop: 8, opacity: 0.85 },
  aboutWrap: { flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6 },
  aboutLink: { color: ocean.text, fontSize: 15, fontWeight: '600', opacity: 0.85 },
});
