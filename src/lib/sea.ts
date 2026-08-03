import { makeMutable } from 'react-native-reanimated';
import { SURFACE_DEPTH } from '../components/DiveScene';

// One shared, persistent sea. The DiveScene lives in the root layout and reads
// these; every screen drives the SAME values, so navigating never remounts the
// canvas and there is no flash. depth 0 = sky, 1 = seabed.
export const seaDepth = makeMutable(SURFACE_DEPTH);
export const seaSurge = makeMutable(0);
export const seaDirection = makeMutable(1);
