import { useRouter } from 'expo-router';
import Constants from 'expo-constants';
import * as Haptics from 'expo-haptics';
import { ChevronRight, Heart, Lock, RotateCcw, Waves } from 'lucide-react-native';
import { useEffect } from 'react';
import { Pressable, ScrollView, StyleSheet, Switch, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { Easing, withTiming, type SharedValue } from 'react-native-reanimated';
import { BreathPicker } from './BreathPicker';
import { CloseOrb } from './CloseOrb';
import { useWaveStore } from '../store/useWaveStore';
import { ocean } from '../theme/ocean';

type Props = {
  depth: SharedValue<number>;
  onClose: () => void;
};

// Settings as a gentle dip below the surface: glass cards floating over the
// living sea, grouped into small titled sections. Closing rises back home.
const SETTINGS_DEPTH = 0.3;

const GLASS = 'rgba(15,44,64,0.72)';
const GLASS_LINE = 'rgba(27,71,97,0.8)';

export function SettingsFlow({ depth, onClose }: Props) {
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const setOnboarded = useWaveStore((s) => s.setOnboarded);
  const soundEnabled = useWaveStore((s) => s.soundEnabled);
  const setSoundEnabled = useWaveStore((s) => s.setSoundEnabled);

  // Entry: dip just below the waterline.
  useEffect(() => {
    depth.value = withTiming(SETTINGS_DEPTH, { duration: 1200, easing: Easing.inOut(Easing.cubic) });
  }, [depth]);

  const replay = () => {
    Haptics.selectionAsync();
    setOnboarded(false);
    onClose();
  };

  const toggleSound = (v: boolean) => {
    Haptics.selectionAsync();
    setSoundEnabled(v);
  };

  return (
    <View style={styles.root}>
      <ScrollView
        style={styles.scroll}
        contentContainerStyle={[
          styles.content,
          { paddingTop: insets.top + 64, paddingBottom: insets.bottom + 48 },
        ]}
        showsVerticalScrollIndicator={false}
      >
        <Text style={[styles.h1, styles.shadow]}>Settings</Text>

        <Text style={[styles.kicker, styles.shadow]}>Breathing</Text>
        <BreathPicker />

        <Text style={[styles.kicker, styles.shadow]}>Sound</Text>
        <View style={styles.card}>
          <View style={styles.row}>
            <View style={styles.rowIcon}>
              <Waves color={ocean.crest} size={20} strokeWidth={2.2} />
            </View>
            <View style={{ flex: 1 }}>
              <Text style={styles.rowTitle}>Ocean sound</Text>
              <Text style={styles.rowSub}>Waves on the surface, muffled as you dive.</Text>
            </View>
            <Switch
              value={soundEnabled}
              onValueChange={toggleSound}
              trackColor={{ true: ocean.crest, false: GLASS_LINE }}
              thumbColor="#fff"
            />
          </View>
        </View>

        <Text style={[styles.kicker, styles.shadow]}>Surf</Text>
        <View style={styles.card}>
          <Pressable style={styles.row} onPress={replay}>
            <View style={styles.rowIcon}>
              <RotateCcw color={ocean.crest} size={20} strokeWidth={2.2} />
            </View>
            <View style={{ flex: 1 }}>
              <Text style={styles.rowTitle}>Replay the intro</Text>
              <Text style={styles.rowSub}>Take the dive through the science again.</Text>
            </View>
            <ChevronRight color={ocean.textFaint} size={20} strokeWidth={2.2} />
          </Pressable>
          <Pressable style={[styles.row, styles.rowDivider]} onPress={() => router.push('/support')}>
            <View style={styles.rowIcon}>
              <Heart color={ocean.crest} size={20} strokeWidth={2.2} />
            </View>
            <View style={{ flex: 1 }}>
              <Text style={styles.rowTitle}>Surf Deep</Text>
              <Text style={styles.rowSub}>Free forever. Deep is a one-time thank-you.</Text>
            </View>
            <ChevronRight color={ocean.textFaint} size={20} strokeWidth={2.2} />
          </Pressable>
        </View>

        <View style={styles.note}>
          <Lock color={ocean.textFaint} size={15} strokeWidth={2.2} />
          <Text style={styles.noteText}>
            Nothing you enter ever leaves your phone. No account, no cloud, no tracking. When your
            device asks for reduced motion, Surf listens.
          </Text>
        </View>

        <Text style={styles.version}>Surf v{Constants.expoConfig?.version ?? '1.0.0'}</Text>
      </ScrollView>

      <CloseOrb onPress={onClose} style={[styles.close, { top: insets.top + 12 }]} />
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1 },
  scroll: { flex: 1 },
  content: { paddingHorizontal: 24 },
  shadow: { textShadowColor: 'rgba(0,0,0,0.45)', textShadowRadius: 12, textShadowOffset: { width: 0, height: 1 } },
  h1: { color: ocean.text, fontSize: 36, fontWeight: '800', letterSpacing: -0.5 },
  kicker: {
    color: '#9fc3d4',
    fontSize: 13,
    fontWeight: '800',
    letterSpacing: 0.6,
    textTransform: 'uppercase',
    marginTop: 28,
    marginBottom: 10,
  },
  card: {
    backgroundColor: GLASS,
    borderRadius: 20,
    borderWidth: 1,
    borderColor: GLASS_LINE,
    overflow: 'hidden',
  },
  row: { flexDirection: 'row', alignItems: 'center', gap: 14, paddingVertical: 16, paddingHorizontal: 16 },
  rowDivider: { borderTopWidth: 1, borderTopColor: 'rgba(27,71,97,0.5)' },
  rowIcon: { width: 24, alignItems: 'center' },
  rowTitle: { color: ocean.text, fontSize: 17, fontWeight: '700' },
  rowSub: { color: ocean.textDim, fontSize: 13, fontWeight: '500', marginTop: 3 },
  note: { flexDirection: 'row', gap: 10, marginTop: 30, paddingHorizontal: 4 },
  noteText: { flex: 1, color: '#9fc3d4', fontSize: 13, lineHeight: 20, fontWeight: '500' },
  version: { color: ocean.textFaint, fontSize: 12, fontWeight: '600', textAlign: 'center', marginTop: 30 },
  close: { position: 'absolute', right: 24 },
});
