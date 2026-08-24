import Constants from 'expo-constants';
import { Platform } from 'react-native';
import Purchases, {
  LOG_LEVEL,
  type CustomerInfo,
  type PurchasesPackage,
} from 'react-native-purchases';
import { useWaveStore } from '../store/useWaveStore';

// RevenueCat wiring for Surf Plus: a single, optional, one-time unlock (a
// non-consumable "Lifetime" product) that only ever unlocks cosmetics and
// extras. Surf's help is free forever and none of this ever gates it. The
// unlock is driven by a RevenueCat entitlement, so it restores across
// reinstalls and devices. Everything degrades gracefully: if the key or
// offering is missing, the app runs exactly the same and the Plus screen just
// shows an unavailable state.

const extra = (Constants.expoConfig?.extra ?? {}) as {
  revenueCat?: { iosApiKey?: string; androidApiKey?: string; entitlementId?: string };
};
const IOS_KEY = extra.revenueCat?.iosApiKey?.trim() || '';
const ANDROID_KEY = extra.revenueCat?.androidApiKey?.trim() || '';
// Must match the entitlement IDENTIFIER in the RevenueCat dashboard exactly.
export const PLUS_ENTITLEMENT = extra.revenueCat?.entitlementId?.trim() || 'Surf Pro';

let configured = false;

// Whether the customer currently holds the Plus entitlement.
function hasPlus(info: CustomerInfo): boolean {
  return typeof info.entitlements.active[PLUS_ENTITLEMENT] !== 'undefined';
}

// The store's `isSupporter` flag is our single internal gate for cosmetics and
// extras. We mirror the entitlement onto it (true or false) so a refund also
// correctly re-locks, and a restore re-unlocks.
function syncPlus(info: CustomerInfo) {
  const unlocked = hasPlus(info);
  if (useWaveStore.getState().isSupporter !== unlocked) {
    useWaveStore.getState().setSupporter(unlocked);
  }
}

// Configure once, at app start. Safe to call on every launch.
export async function configurePurchases(): Promise<void> {
  if (configured) return;
  const apiKey = Platform.select({ ios: IOS_KEY, android: ANDROID_KEY, default: '' }) ?? '';
  if (!apiKey) {
    if (__DEV__) console.warn('[RevenueCat] no API key set; Plus stays in unavailable state.');
    return;
  }
  try {
    if (__DEV__) Purchases.setLogLevel(LOG_LEVEL.DEBUG);
    Purchases.configure({ apiKey });
    configured = true;
    // Keep Plus in sync whenever entitlements change (purchase, restore, refund).
    Purchases.addCustomerInfoUpdateListener(syncPlus);
    const info = await Purchases.getCustomerInfo();
    syncPlus(info);
  } catch (e) {
    if (__DEV__) console.warn('[RevenueCat] configure failed', e);
  }
}

export function isPurchasesReady(): boolean {
  return configured;
}

// The Plus package to buy: the first package in the current offering (the
// single Lifetime unlock). Null if the SDK is not configured or no offering is
// set up yet.
export async function fetchPlusPackage(): Promise<PurchasesPackage | null> {
  if (!configured) return null;
  try {
    const offerings = await Purchases.getOfferings();
    return offerings.current?.availablePackages?.[0] ?? null;
  } catch (e) {
    if (__DEV__) console.warn('[RevenueCat] getOfferings failed', e);
    return null;
  }
}

export type PurchaseResult = 'success' | 'cancelled' | 'error';

export async function purchasePlus(pkg: PurchasesPackage): Promise<PurchaseResult> {
  try {
    const { customerInfo } = await Purchases.purchasePackage(pkg);
    syncPlus(customerInfo);
    return hasPlus(customerInfo) ? 'success' : 'error';
  } catch (e) {
    // userCancelled is a normal, silent outcome, not an error to surface.
    if ((e as { userCancelled?: boolean })?.userCancelled) return 'cancelled';
    if (__DEV__) console.warn('[RevenueCat] purchase failed', e);
    return 'error';
  }
}

// Restore across reinstalls / new devices. Returns whether Plus was found.
export async function restorePlus(): Promise<boolean> {
  if (!configured) return false;
  try {
    const info = await Purchases.restorePurchases();
    syncPlus(info);
    return hasPlus(info);
  } catch (e) {
    if (__DEV__) console.warn('[RevenueCat] restore failed', e);
    return false;
  }
}
