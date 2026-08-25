import { useRouter } from 'expo-router';
import * as Haptics from 'expo-haptics';
import * as Linking from 'expo-linking';
import { useEffect, useState } from 'react';
import { Pressable, StyleSheet, Text, useWindowDimensions, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import Animated, {
  Easing,
  FadeIn,
  FadeOut,
  useSharedValue,
  withDelay,
  withTiming,
} from 'react-native-reanimated';
import { ArrowDown, BookOpen, Brush, Settings, Shield } from 'lucide-react-native';
import { AboutFlow } from '../components/AboutFlow';
import { GuardFlow } from '../components/GuardFlow';
import { DiveScene, SURFACE_DEPTH } from '../components/DiveScene';
import { beginRide, endRide, setDepthProvider, setOnHome, setSoundEnabled } from '../lib/sound';
import { JournalFlow } from '../components/JournalFlow';
import { OnboardingFlow } from '../components/OnboardingFlow';
import { RideFlow } from '../components/RideFlow';
import { SettingsFlow } from '../components/SettingsFlow';
import { ThemesFlow } from '../components/ThemesFlow';
import { useReduceMotion } from '../hooks/useReduceMotion';
import { useWaveStore } from '../store/useWaveStore';
import { ocean } from '../theme/ocean';

// Deep ink for the surface icons: they sit on the bright sky, near the sun.
const ICON_INK = '#0d3247';

// The whole experience lives on one screen over one persistent sea: onboarding,
// the calm surface (home), and the ride are layers that cross-fade. The canvas
// never remounts, so there is never a flash. depth 0 = sky, 1 = seabed.
export default function Home() {
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const { height } = useWindowDimensions();
  const reduceMotion = useReduceMotion();
  const hasOnboarded = useWaveStore((s) => s.hasOnboarded);
  const hasHydrated = useWaveStore((s) => s._hasHydrated);
  const setOnboarded = useWaveStore((s) => s.setOnboarded);
  const guardIntroSeen = useWaveStore((s) => s.guardIntroSeen);
  const setGuardIntroSeen = useWaveStore((s) => s.setGuardIntroSeen);
  const soundEnabled = useWaveStore((s) => s.soundEnabled);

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
  // Master visibility for the "SURF" wordmark: only shown on the home surface,
  // so depth crossing the surface band during onboarding never flashes it in.
  const wordmark = useSharedValue(0);

  // What sits on top of the sea right now: the calm surface, a ride, the
  // science deep-dive, the journal, or the settings. All are layers over the
  // same canvas: nothing ever leaves the sea.
  const [mode, setMode] = useState<
    'surface' | 'ride' | 'about' | 'journal' | 'settings' | 'themes' | 'guard'
  >('surface');
  // Whether the current ride was opened by an interception (deep link / shield)
  // rather than tapped from home: the ride shows a gentle acknowledgement.
  const [rideIntercepted, setRideIntercepted] = useState(false);
  // A deep link asked for a wave; consumed once the app is ready (effect below).
  const [pendingRide, setPendingRide] = useState(false);

  const onHome = hasHydrated && hasOnboarded && mode === 'surface';

  // Keep the wordmark's (shader-heavy) subtree mounted only around the home:
  // mount at once on arrival, unmount shortly after leaving so its 200ms fade
  // finishes first. Rides and other layers then never pay for it.
  const [wordmarkMounted, setWordmarkMounted] = useState(onHome);
  useEffect(() => {
    if (onHome) {
      setWordmarkMounted(true);
      return;
    }
    const id = setTimeout(() => setWordmarkMounted(false), 400);
    return () => clearTimeout(id);
  }, [onHome]);

  // Whenever we come back to rest on the surface (after onboarding, a ride, or
  // the deep-dive), rise the sea gently back up.
  useEffect(() => {
    if (onHome) {
      surge.value = 0;
      breathAmp.value = 0;
      sprout.value = 0;
      depth.value = withTiming(SURFACE_DEPTH, { duration: 1600, easing: Easing.inOut(Easing.cubic) });
    }
    // Fade the wordmark in only once we settle on home; hide it at once when we
    // leave, before any depth animation can sweep the surface band.
    wordmark.value = onHome
      ? withDelay(500, withTiming(1, { duration: 700 }))
      : withTiming(0, { duration: 200 });
  }, [onHome, depth, surge, breathAmp, sprout, wordmark]);

  // Let the ambience follow the shared sea's depth everywhere: sky (quiet) ->
  // surface (full) -> deep (muffled), across onboarding, home, ride and about.
  useEffect(() => {
    setDepthProvider(() => depth.value);
  }, [depth]);

  // Apply the persisted sound preference once we know it.
  useEffect(() => {
    if (hasHydrated) setSoundEnabled(soundEnabled);
  }, [hasHydrated, soundEnabled]);

  // A ride adds a slow diminishing on top of the depth-driven ambience; every
  // other scene rests at full. The gentle piano only plays on the resting home.
  useEffect(() => {
    if (mode === 'ride') beginRide();
    else endRide();
  }, [mode]);

  useEffect(() => {
    setOnHome(onHome);
  }, [onHome]);

  // The interception hook: `surf://?action=ride` (fired by a Shortcuts
  // automation when the user opens a distracting app, or later by the Screen
  // Time shield) opens the app straight into a wave. We clear the param after
  // handling so firing the same link again re-triggers it. Ignored until the
  // user has hydrated and onboarded, so it never hijacks a first launch.
  // The interception hook. `surf://?action=ride` (or `surf://ride`) — fired by a
  // Shortcuts automation when a distracting app is opened, or later by the Screen
  // Time shield — marks a wave pending. We use expo-linking directly instead of
  // router params: it never calls navigation (so it can't crash during the
  // cold-start mount) and it fires on every open, even for an identical URL.
  useEffect(() => {
    const handle = (url: string | null) => {
      if (!url) return;
      const { queryParams, hostname, path } = Linking.parse(url);
      if (queryParams?.action === 'ride' || hostname === 'ride' || path === 'ride') {
        setPendingRide(true);
      }
    };
    Linking.getInitialURL().then(handle);
    const sub = Linking.addEventListener('url', (e) => handle(e.url));
    return () => sub.remove();
  }, []);

  // Consume a pending wave once hydrated, onboarded and resting on the surface,
  // so it never hijacks a first launch or interrupts a ride already in progress.
  useEffect(() => {
    if (pendingRide && hasHydrated && hasOnboarded && mode !== 'ride') {
      Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
      setRideIntercepted(true);
      setMode('ride');
      setPendingRide(false);
    }
  }, [pendingRide, hasHydrated, hasOnboarded, mode]);

  // Surface "The Guard" intro exactly once, shortly after the home first settles,
  // so real users discover the interception without hunting for the icon. An
  // interception in flight always wins; a wave in progress is never interrupted.
  useEffect(() => {
    if (hasHydrated && hasOnboarded && !guardIntroSeen && !pendingRide && mode === 'surface') {
      const id = setTimeout(() => {
        setGuardIntroSeen(true);
        setMode('guard');
      }, 1100);
      return () => clearTimeout(id);
    }
  }, [hasHydrated, hasOnboarded, guardIntroSeen, pendingRide, mode, setGuardIntroSeen]);

  if (!hasHydrated) return null;

  const ride = () => {
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
    setRideIntercepted(false);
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
        wordmark={wordmark}
        showWordmark={wordmarkMounted}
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
            intercepted={rideIntercepted}
            onDone={() => {
              setRideIntercepted(false);
              setMode('surface');
            }}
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
      ) : mode === 'journal' ? (
        <Animated.View
          key="journal"
          style={StyleSheet.absoluteFill}
          entering={FadeIn.duration(500)}
          exiting={FadeOut.duration(400)}
        >
          <JournalFlow depth={depth} onClose={() => setMode('surface')} />
        </Animated.View>
      ) : mode === 'settings' ? (
        <Animated.View
          key="settings"
          style={StyleSheet.absoluteFill}
          entering={FadeIn.duration(500)}
          exiting={FadeOut.duration(400)}
        >
          <SettingsFlow depth={depth} onClose={() => setMode('surface')} />
        </Animated.View>
      ) : mode === 'themes' ? (
        <Animated.View
          key="themes"
          style={StyleSheet.absoluteFill}
          entering={FadeIn.duration(500)}
          exiting={FadeOut.duration(400)}
        >
          <ThemesFlow depth={depth} onClose={() => setMode('surface')} />
        </Animated.View>
      ) : mode === 'guard' ? (
        <Animated.View
          key="guard"
          style={StyleSheet.absoluteFill}
          entering={FadeIn.duration(500)}
          exiting={FadeOut.duration(400)}
        >
          <GuardFlow
            depth={depth}
            onClose={() => setMode('surface')}
            onTest={() => {
              setRideIntercepted(true);
              setMode('ride');
            }}
          />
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
            {/* dark ink: these only exist over the sunlit surface sky, and they
                stay readable even when they cross the sun */}
            <View style={styles.top} pointerEvents="box-none">
              <View style={styles.icons}>
                <Pressable
                  onPress={() => {
                    Haptics.selectionAsync();
                    setMode('themes');
                  }}
                  hitSlop={12}
                >
                  <Brush color={ICON_INK} size={23} strokeWidth={2.2} />
                </Pressable>
                <Pressable
                  onPress={() => {
                    Haptics.selectionAsync();
                    setMode('journal');
                  }}
                  hitSlop={12}
                >
                  <BookOpen color={ICON_INK} size={23} strokeWidth={2.2} />
                </Pressable>
                <Pressable
                  onPress={() => {
                    Haptics.selectionAsync();
                    setMode('guard');
                  }}
                  hitSlop={12}
                >
                  <Shield color={ICON_INK} size={23} strokeWidth={2.2} />
                </Pressable>
                <Pressable
                  onPress={() => {
                    Haptics.selectionAsync();
                    setMode('settings');
                  }}
                  hitSlop={12}
                >
                  <Settings color={ICON_INK} size={23} strokeWidth={2.2} />
                </Pressable>
              </View>
            </View>

            {/* pushed below the wordmark's submerged letters */}
            <View
              style={[styles.center, { transform: [{ translateY: height * 0.1 }] }]}
              pointerEvents="none"
            >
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
