import { useRouter } from 'expo-router';
import * as Haptics from 'expo-haptics';
import { X } from 'lucide-react-native';
import { useEffect, useState } from 'react';
import {
  Pressable,
  StyleSheet,
  Text,
  useWindowDimensions,
  View,
} from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import Animated, {
  Easing,
  useAnimatedScrollHandler,
  withTiming,
  type SharedValue,
} from 'react-native-reanimated';
import { ocean } from '../theme/ocean';

type Props = {
  depth: SharedValue<number>;
  onClose: () => void;
};

// The science, told as a horizontal dive: each swipe takes you one card further
// and a little deeper into the same sea. Replaces the old opaque /about screen.
const START_DEPTH = 0.5;
const END_DEPTH = 0.88;

const CARDS = [
  {
    kicker: 'Why 90 seconds',
    title: 'An urge is a wave,\nnot a command.',
    body:
      'Urge surfing comes from Mindfulness-Based Relapse Prevention (Bowen, Marlatt). Cravings rise, crest, and fall on their own, usually within minutes, if you watch them instead of fighting or feeding them.',
  },
  {
    kicker: 'The pause',
    title: 'A short pause changes\nwhat you do next.',
    body:
      'In a field study of the one sec app (PNAS, 2023), adding a brief pause before opening an app led people to abandon about 36% of those impulsive opens. The wave loses most of its pull while you wait.',
  },
  {
    kicker: 'Naming it',
    title: 'Naming the feeling\nturns the volume down.',
    body:
      'Putting feelings into words, what researchers call affect labelling, lowers activity in the brain’s threat centre (Lieberman et al.). Rating your urge from 0 to 10 is a small version of exactly that.',
  },
  {
    kicker: 'Honest limits',
    title: 'A tool for the moment,\nnot a cure.',
    body:
      'These studies are about attention and craving in general, not proof that Surf specifically will change your habits. Surf never blocks anything, tracks nothing, and nothing you enter ever leaves your phone.',
  },
];

export function AboutFlow({ depth, onClose }: Props) {
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const { width } = useWindowDimensions();
  const [page, setPage] = useState(0);

  // Entry: sink from the surface down to the reading depth.
  useEffect(() => {
    depth.value = withTiming(START_DEPTH, { duration: 1400, easing: Easing.inOut(Easing.cubic) });
  }, [depth]);

  // Horizontal scroll drives the descent: the further you swipe, the deeper you are.
  const onScroll = useAnimatedScrollHandler({
    onScroll: (e) => {
      const progress = e.contentOffset.x / (width * (CARDS.length - 1));
      depth.value = START_DEPTH + progress * (END_DEPTH - START_DEPTH);
    },
  });

  return (
    <View style={styles.root}>
      <Animated.ScrollView
        horizontal
        pagingEnabled
        showsHorizontalScrollIndicator={false}
        onScroll={onScroll}
        scrollEventThrottle={16}
        onMomentumScrollEnd={(e) => {
          const p = Math.round(e.nativeEvent.contentOffset.x / width);
          if (p !== page) {
            Haptics.selectionAsync();
            setPage(p);
          }
        }}
      >
        {CARDS.map((c, i) => (
          <View
            key={c.kicker}
            style={[
              styles.card,
              { width, paddingTop: insets.top + 76, paddingBottom: insets.bottom + 90 },
            ]}
          >
            <View style={styles.spacer} />
            <Text style={[styles.kicker, styles.shadow]}>{c.kicker}</Text>
            <Text style={[styles.title, styles.shadow]}>{c.title}</Text>
            <Text style={[styles.body, styles.shadow]}>{c.body}</Text>
            {i === CARDS.length - 1 && (
              <Pressable onPress={() => router.push('/support')} hitSlop={10}>
                <Text style={[styles.tip, styles.shadow]}>
                  Surf is free. Leave a tip if it helped
                </Text>
              </Pressable>
            )}
            <View style={styles.spacer} />
            {i === 0 && (
              <Text style={[styles.swipeHint, styles.shadow]}>swipe to go deeper</Text>
            )}
          </View>
        ))}
      </Animated.ScrollView>

      {/* close, floating over the pages */}
      <Pressable
        onPress={onClose}
        hitSlop={14}
        style={[styles.close, { top: insets.top + 16 }]}
      >
        <X color={ocean.text} size={24} strokeWidth={2.2} />
      </Pressable>

      {/* page dots */}
      <View style={[styles.dots, { bottom: insets.bottom + 28 }]} pointerEvents="none">
        {CARDS.map((_, i) => (
          <View key={i} style={[styles.dot, i === page && styles.dotOn]} />
        ))}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1 },
  card: { flex: 1, paddingHorizontal: 32 },
  spacer: { flex: 1 },
  shadow: { textShadowColor: 'rgba(0,0,0,0.45)', textShadowRadius: 12, textShadowOffset: { width: 0, height: 1 } },
  kicker: {
    color: ocean.crest,
    fontSize: 15,
    fontWeight: '700',
    letterSpacing: 0.5,
    textTransform: 'uppercase',
    marginBottom: 14,
  },
  title: { color: ocean.text, fontSize: 34, fontWeight: '800', lineHeight: 40, letterSpacing: -0.5 },
  body: { color: '#cfe3ee', fontSize: 17, lineHeight: 26, marginTop: 18 },
  tip: { color: ocean.crest, fontSize: 15, fontWeight: '700', marginTop: 22 },
  swipeHint: {
    color: ocean.text,
    opacity: 0.6,
    fontSize: 13,
    fontWeight: '600',
    textAlign: 'center',
    marginBottom: 6,
  },
  close: { position: 'absolute', right: 24 },
  dots: {
    position: 'absolute',
    left: 0,
    right: 0,
    flexDirection: 'row',
    justifyContent: 'center',
    gap: 8,
  },
  dot: {
    width: 7,
    height: 7,
    borderRadius: 4,
    backgroundColor: 'rgba(255,255,255,0.3)',
  },
  dotOn: { backgroundColor: ocean.crest },
});
