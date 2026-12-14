/* Surf 2.0's sea, for the landing page: the app's SeaPainter (DiveScene.swift, via the Kotlin port DiveScene.kt) on a
 * Canvas 2D, every number kept. It draws the Sunlit sky dressing (sky, sun, soft clouds, cloud shapes, birds, wind
 * streaks) above the page's waterline, and the sea's creatures below it, each fading in over its own depth band.
 * The page draws its own surface, foam, wordmark, seabed and reef.
 *
 * The sky is the app's sky for a surface at the page's waterline: the depth whose waterline would sit at waterY drives
 * it, so the sky rises with the page's water at the app's own parallax. As in the app, the cloud shapes and birds sit
 * above the home view; they come into view only when the parallax shrinks (motion 0.15).
 *
 *   var sea = SurfSea.create(canvas);
 *   sea.resize(cssW, cssH, devicePixelRatio);      // on load and on every resize
 *   sea.draw(performance.now(), { depth, waterY, motion });
 *     depth   the app's Sea.depth (0.16 = home, 1 = seabed)
 *     waterY  the page's waterline, CSS px from the top (negative once it has left the screen)
 *     motion  1, or 0.15 under reduced motion (the app's parallax factor)
 *
 * Units: it draws in the app's points, scaled by S = clamp(min(cssH / 620, cssW / 390), 1, 1.6) CSS px per point,
 * so a phone draws 1:1 and a laptop a little larger. A wider screen is cut into n strips of about a phone's width
 * (n = round(W / 480), 1 to 4) and every creature but the whale, the manta and the angler swims once per strip.
 * Anything blurred is drawn once per size into offscreen canvases (blur via shadowBlur, which every browser has).
 */
(function () {
  'use strict';

  // Rig art from SeaRigs.kt (generated from SeaRigs.swift): SVG paths, colours, clips, pivots and motions.
  var CLIPS = {"clip_clown":"M-17.5 0C-17.5 -5.52 -10.56 -10 -2 -10C6.56 -10 13.5 -5.52 13.5 0C13.5 5.52 6.56 10 -2 10C-10.56 10 -17.5 5.52 -17.5 0Z","clip_bfly":"M-10 0C-10 -6.63 -4.85 -12 1.5 -12C7.85 -12 13 -6.63 13 0C13 6.63 7.85 12 1.5 12C-4.85 12 -10 6.63 -10 0Z","clip_dol_f":"M-26 -26L2.3 -26L2.3 26L-26 26Z","clip_dol_r":"M2 -26L26 -26L26 26L2 26Z","clip_man_l":"M-30 -30L-8.5 -30L-8.5 30L-30 30Z","clip_man_r":"M8.5 -30L30 -30L30 30L8.5 30Z","clip_man_c":"M-8.8 -30L8.8 -30L8.8 30L-8.8 30Z"};
  var RIGS = {"clownfish":{"root":["swing",-17.0,0.0,-2.0,0.35,0.0],"shiftY":0.0,"box":[-17.5,-15.5,23.6,14.5],"parts":[{"m":["swing",11.0,0.0,15.0,0.35,0.0],"s":[["M10.5 -3C15 -4.5 18.5 -9.5 21.5 -9C23.6 -4 23.6 4 21.5 9C18.5 9.5 15 4.5 10.5 3Z","#d9571c"]]},{"m":["swing",0.0,-8.0,4.0,0.35,-0.17],"s":[["M-10 -8.5C-8 -13.5 -2 -15.5 3 -12.5C4 -14.5 8 -13 9.5 -7.5Z","#d9571c"]]},{"m":["swing",-2.0,9.0,-6.0,0.35,-0.17],"s":[["M-6 9C-5 13.5 0 14.5 3 12.5C3.5 11 3 9.5 2 8.5Z","#d9571c"]]},{"m":null,"s":[["M-17.5 0C-17.5 -5.52 -10.56 -10 -2 -10C6.56 -10 13.5 -5.52 13.5 0C13.5 5.52 6.56 10 -2 10C-10.56 10 -17.5 5.52 -17.5 0Z","#ff8a3d"],["M-7.5 -12C-4.8 -4 -4.8 4 -7.5 12","#ffffff","clip_clown",4.6],["M4 -12C7 -4 7 4 4 12","#ffffff","clip_clown",4.6],["M-14.1 -2.2A1.5 1.5 0 1 0 -11.1 -2.2A1.5 1.5 0 1 0 -14.1 -2.2Z","#241704"]]}]},"parrotfish":{"root":["swing",-18.0,0.0,-2.0,0.35,0.0],"shiftY":0.0,"box":[-18.8,-15.0,22.5,14.0],"parts":[{"m":["swing",13.0,0.0,15.0,0.35,0.0],"s":[["M12.5 -2.8C16 -3.5 19 -8 22.5 -10.5C20.8 -4 20.8 4 22.5 10.5C19 8 16 3.5 12.5 2.8Z","#e0679f"]]},{"m":["swing",1.0,-8.0,3.0,0.35,-0.17],"s":[["M-9 -9.8C-6 -14.8 5 -15 12.5 -4.5Z","#e0679f"]]},{"m":["swing",5.0,8.0,-5.0,0.35,-0.17],"s":[["M0 10C2 14 8 13.5 11.5 5Z","#e0679f"]]},{"m":null,"s":[["M-18 0.5C-18.5 -6 -11 -10.8 -2 -10.8C6 -10.8 11.5 -6.5 14.5 -2.5L14.5 2.5C11.5 6.5 6 10.3 -2 10.3C-11 10.3 -17.5 7 -18 0.5Z","#35b8a2"],["M-16.5 4.5C-10 8.4 2 9 12.5 3.4C9 7.6 3 10 -2 10C-9 10 -14.5 8 -16.5 4.5Z","#8fe0c4"],["M-18.3 0.6C-18.8 -1.8 -17.2 -3.4 -15.2 -3.2L-14.6 3.6C-16.6 4.4 -18.4 3 -18.3 0.6Z","#1f8a84"],["M-11.9 -3.4A1.5 1.5 0 1 0 -8.9 -3.4A1.5 1.5 0 1 0 -11.9 -3.4Z","#241704"]]}]},"lanternfish":{"root":["swing",-18.0,0.0,-2.0,0.28,0.0],"shiftY":0.0,"box":[-18.0,-12.6,21.5,11.0],"parts":[{"m":["swing",12.5,0.0,15.0,0.28,0.0],"s":[["M12.5 -1.8C15.5 -2.5 18.5 -6.5 21.5 -9C20.5 -3.5 20.5 3.5 21.5 9C18.5 6.5 15.5 2.5 12.5 1.8Z","#2c4563"]]},{"m":["swing",1.5,-7.5,5.0,0.28,-0.14],"s":[["M-3 -8.2C-1 -12.6 4 -12.6 6 -6.8Z","#2c4563"]]},{"m":["swing",4.5,6.5,-6.0,0.28,-0.14],"s":[["M1 7.6C2 11 6.5 10.6 8 5.5Z","#2c4563"]]},{"m":null,"s":[["M-18 0C-18 -5 -12 -8.5 -4 -8.5C4 -8.5 10 -5 14 -1.5L14 1.5C10 5 4 8 -4 8C-12 8 -18 5 -18 0Z","#41608a"],["M-7.5 4.3A1.5 1.5 0 1 0 -4.5 4.3A1.5 1.5 0 1 0 -7.5 4.3Z","#8fe6f2"],["M-2 4.3A1.5 1.5 0 1 0 1 4.3A1.5 1.5 0 1 0 -2 4.3Z","#8fe6f2"],["M3.5 3.6A1.5 1.5 0 1 0 6.5 3.6A1.5 1.5 0 1 0 3.5 3.6Z","#8fe6f2"],["M8.5 2.4A1.5 1.5 0 1 0 11.5 2.4A1.5 1.5 0 1 0 8.5 2.4Z","#8fe6f2"],["M-14.2 -2A2.6 2.6 0 1 0 -9 -2A2.6 2.6 0 1 0 -14.2 -2Z","#dfe9f2"],["M-13.4 -2A1.4 1.4 0 1 0 -10.6 -2A1.4 1.4 0 1 0 -13.4 -2Z","#241704"]]}]},"butterflyfish":{"root":["swing",-18.6,0.0,-2.0,0.35,0.0],"shiftY":0.0,"box":[-18.6,-18.5,21.2,17.5],"parts":[{"m":["swing",11.5,0.0,15.0,0.35,0.0],"s":[["M11.5 -2.6C14.5 -3 17.5 -6.4 20 -7.4C21.2 -3 21.2 3 20 7.4C17.5 6.4 14.5 3 11.5 2.6Z","#dd9a22"]]},{"m":["swing",3.0,-8.0,2.5,0.35,-0.17],"s":[["M-6 -9.5C-4 -16.5 6 -18.5 12 -9.5C12.6 -7 12 -5 11 -3.5Z","#dd9a22"]]},{"m":["swing",4.0,8.0,-2.5,0.35,-0.17],"s":[["M-3 10.5C-1 17 8 17.5 12 8.5C12.5 6.5 12 5 11 3.5Z","#dd9a22"]]},{"m":null,"s":[["M-8 -5C-12 -4.4 -15.6 -2.6 -18.6 -0.2C-15.6 2 -12 3.4 -8 4Z","#f2cf4e"],["M-10 0C-10 -6.63 -4.85 -12 1.5 -12C7.85 -12 13 -6.63 13 0C13 6.63 7.85 12 1.5 12C-4.85 12 -10 6.63 -10 0Z","#f2cf4e"],["M-4.4 -14C-7.6 -5 -7.6 4 -5 14","#2b1a14","clip_bfly",3.2],["M-8 -1.8A1.1 1.1 0 1 0 -5.8 -1.8A1.1 1.1 0 1 0 -8 -1.8Z","#ffffff"]]}]},"turtle":{"root":null,"shiftY":0.0,"box":[-22.8,-12.5,22.5,18.5],"parts":[{"m":["stroke",2.5,4.0,16.0,2.6,-0.5],"s":[["M0 3.5C0 9 -2 13 -5.5 15.5C0.5 14.5 4.5 10 5.5 5Z","#6ea352"]]},{"m":["stroke",11.5,3.5,12.0,2.6,-0.9],"s":[["M12 2C15.5 5 19.5 6.5 22.5 6C21 9.5 15 9.5 10.5 5Z","#8cc46c"]]},{"m":["swing",-9.0,0.0,4.0,2.6,-0.3],"s":[["M-9 -1.5C-11.5 -6.5 -19 -7 -21.5 -2.5C-22.8 0.6 -20 3.6 -16 3.4C-13 3.4 -10.5 3 -9 1.5Z","#8cc46c"],["M-18.6 -2.6A1.4 1.4 0 1 0 -15.8 -2.6A1.4 1.4 0 1 0 -18.6 -2.6Z","#241704"]]},{"m":["stroke",-3.5,4.0,25.0,2.6,0.0],"s":[["M-7 3.5C-9 9 -13 14.5 -18.5 17.5C-12.5 18.5 -4.5 14.5 -0.5 5Z","#8cc46c"]]},{"m":null,"s":[["M-11 2.5C-11 -6 -3 -12.5 4 -12.5C11 -12.5 17 -6 17 2.5C8 4.5 -4 4.5 -11 2.5Z","#3f8f5c"],["M4 -12.5C11 -12.5 17 -6 17 2.5C13.5 3.3 9.5 3.8 5.5 4C9 -1 9.5 -7.5 4 -12.5Z","#2f7549"]]}]},"dolphin":{"root":null,"shiftY":0.0,"box":[-22.5,-17.5,23.4,14.8],"parts":[{"m":["skew",2.0,0.0,12.0,1.8,0.0],"s":[["M17 5.2C19.5 5 21.6 3 23.4 4.2C22.2 6 21.6 8.4 22 11.8C19.4 10.8 17.4 9 16 7.4Z","#587892"],["M-22.5 4.5C-20 3.2 -17.5 2.6 -15.5 1.4C-14 -4.5 -8 -9.5 0 -10.2C8 -10.8 15 -6.5 18 0C19 2 19.6 4 20 6L16.5 7.5C13 4.2 9 3.6 5 5.2C-2 8.2 -10 8.6 -15 6.6C-18 6.8 -20.5 6.2 -22.5 4.5Z","#7193ae","clip_dol_r",0],["M-22.5 4.5C-17 5.2 -13 4.2 -9 4.6C-3 5.6 5 3.8 11 3.8C7 4.4 2 7.6 -6 8C-12 8.2 -18 6.8 -22.5 4.5Z","#bcd0de","clip_dol_r",0]]},{"m":null,"s":[["M-1 -10.2C1 -14 4.5 -17 8.5 -17.5C7 -14.5 7.2 -11.5 8.4 -9Z","#587892"],["M-22.5 4.5C-20 3.2 -17.5 2.6 -15.5 1.4C-14 -4.5 -8 -9.5 0 -10.2C8 -10.8 15 -6.5 18 0C19 2 19.6 4 20 6L16.5 7.5C13 4.2 9 3.6 5 5.2C-2 8.2 -10 8.6 -15 6.6C-18 6.8 -20.5 6.2 -22.5 4.5Z","#7193ae","clip_dol_f",0],["M-22.5 4.5C-17 5.2 -13 4.2 -9 4.6C-3 5.6 5 3.8 11 3.8C7 4.4 2 7.6 -6 8C-12 8.2 -18 6.8 -22.5 4.5Z","#bcd0de","clip_dol_f",0],["M-13.5 0.3A1.3 1.3 0 1 0 -10.9 0.3A1.3 1.3 0 1 0 -13.5 0.3Z","#241704"]]},{"m":["swing",-6.0,6.5,8.0,1.8,-0.6],"s":[["M-8.5 6.6C-7.5 10.5 -4.5 13.8 -0.5 14.8C-1.2 11.4 -2.2 8.4 -3.4 6.4Z","#587892"]]}]},"manta":{"root":null,"shiftY":0.0,"box":[-23.2,-16.0,23.2,24.0],"parts":[{"m":["swing",0.0,10.0,9.0,2.4,-0.8],"s":[["M-1.1 10.2Q-0.8 11.5 -0.6 12.4Q-0.5 13.3 -0.4 14.1Q-0.3 14.9 -0.4 15.5Q-0.5 16.2 -0.7 16.8Q-0.9 17.4 -1.2 18.1Q-1.4 18.8 -1.6 19.7Q-1.8 20.5 -1.9 21.4Q-2.1 22.2 -2.2 22.8L-2.3 23.4Q-2.1 24 -1.7 23.6L-1.7 23.6Q-1.3 22.4 -1 21.6Q-0.8 20.8 -0.5 20Q-0.2 19.2 0.1 18.5Q0.3 17.9 0.6 17.3Q0.9 16.6 1.1 15.8Q1.3 15.1 1.4 14.1Q1.4 13.1 1.3 12.2Q1.2 11.2 1.1 10.5L1.1 9.8Z","#22394f"]]},{"m":["skew",-8.5,0.0,18.0,2.4,0.0],"s":[["M0 -9C3.5 -9 6 -8 8 -7C13 -8 19 -5.5 23.2 -0.5C18 1 12.5 3.5 8 7C5.5 9.5 2.5 11 0 11.5C-2.5 11 -5.5 9.5 -8 7C-12.5 3.5 -18 1 -23.2 -0.5C-19 -5.5 -13 -8 -8 -7C-6 -8 -3.5 -9 0 -9Z","#2f4f6a","clip_man_l",0]]},{"m":["skew",8.5,0.0,-18.0,2.4,0.0],"s":[["M0 -9C3.5 -9 6 -8 8 -7C13 -8 19 -5.5 23.2 -0.5C18 1 12.5 3.5 8 7C5.5 9.5 2.5 11 0 11.5C-2.5 11 -5.5 9.5 -8 7C-12.5 3.5 -18 1 -23.2 -0.5C-19 -5.5 -13 -8 -8 -7C-6 -8 -3.5 -9 0 -9Z","#2f4f6a","clip_man_r",0],["M23.2 -0.5C18 1 12.5 3.5 8 7C5.5 9.5 2.5 11 0 11.5L0 4C8 3 16 0.5 23.2 -0.5Z","#22394f","clip_man_r",0]]},{"m":null,"s":[["M-6.5 -7.5C-8 -11 -7.5 -14.5 -5 -16C-4.5 -13 -4 -10.5 -3 -8.5ZM6.5 -7.5C8 -11 7.5 -14.5 5 -16C4.5 -13 4 -10.5 3 -8.5Z","#2f4f6a"],["M0 -9C3.5 -9 6 -8 8 -7C13 -8 19 -5.5 23.2 -0.5C18 1 12.5 3.5 8 7C5.5 9.5 2.5 11 0 11.5C-2.5 11 -5.5 9.5 -8 7C-12.5 3.5 -18 1 -23.2 -0.5C-19 -5.5 -13 -8 -8 -7C-6 -8 -3.5 -9 0 -9Z","#2f4f6a","clip_man_c",0],["M23.2 -0.5C18 1 12.5 3.5 8 7C5.5 9.5 2.5 11 0 11.5L0 4C8 3 16 0.5 23.2 -0.5Z","#22394f","clip_man_c",0],["M-12 -3.4C-9 -5.8 -5.4 -5.8 -2.6 -3C-5.4 -1.8 -9 -2 -12 -3.4ZM12 -3.4C9 -5.8 5.4 -5.8 2.6 -3C5.4 -1.8 9 -2 12 -3.4Z","#dfe9f2"]]}]},"jellyfish":{"root":null,"shiftY":-2.5,"box":[-15.5,-19.0,15.5,20.3],"parts":[{"m":["swing",-9.0,2.0,7.0,1.4,0.0],"s":[["M-10.2 1.6Q-10.9 3.8 -11.3 5.4Q-11.7 6.9 -11.9 8.5Q-12.1 10.1 -11.6 11.4Q-11.1 12.6 -10.3 13.6Q-9.6 14.5 -9.2 15.3Q-8.8 16.1 -9 17Q-9.1 18 -9.5 19.1Q-9.9 20.2 -10.2 21L-10.5 21.8Q-10.3 22.8 -9.5 22.2L-9.5 22.2Q-8.7 20.7 -8.2 19.6Q-7.6 18.4 -7.4 17.2Q-7.2 15.9 -7.6 14.8Q-8 13.6 -8.7 12.7Q-9.3 11.7 -9.6 10.8Q-9.9 9.9 -9.7 8.7Q-9.5 7.4 -9 6Q-8.5 4.5 -8.2 3.5L-7.8 2.4Z","#8f78d8"]]},{"m":["swing",-3.5,2.0,7.0,1.4,-0.56],"s":[["M-5.7 1.4Q-6.1 3.3 -6.4 4.8Q-6.7 6.2 -6.7 7.7Q-6.8 9.3 -6.1 10.5Q-5.5 11.7 -4.8 12.4Q-4 13.1 -3.7 13.6Q-3.3 14.1 -3.4 15.1Q-3.5 16.2 -3.8 17.5Q-4.2 18.8 -4.5 19.8L-4.7 20.7Q-4.4 22 -3.3 21.3L-3.3 21.3Q-2.4 19.4 -1.8 18.1Q-1.3 16.7 -1 15.3Q-0.7 13.9 -1.1 12.7Q-1.6 11.5 -2.2 10.6Q-2.8 9.8 -3 9.3Q-3.2 8.7 -3 7.8Q-2.8 6.9 -2.4 5.7Q-2 4.5 -1.6 3.6L-1.3 2.6Z","#a996e8"]]},{"m":["swing",3.5,2.0,7.0,1.4,-1.12],"s":[["M1.3 2.6Q2 4.5 2.4 5.7Q2.8 6.9 3 7.8Q3.2 8.7 3 9.3Q2.8 9.9 2.2 10.7Q1.6 11.5 1.2 12.7Q0.7 13.8 0.9 15.1Q1.1 16.4 1.6 17.5Q2 18.7 2.4 19.5L2.7 20.3Q3.9 21.1 4.3 19.7L4.3 19.7Q3.9 18.1 3.6 17Q3.3 15.9 3.3 15.1Q3.3 14.2 3.7 13.7Q4.1 13.2 4.8 12.4Q5.5 11.7 6.2 10.5Q6.8 9.3 6.7 7.7Q6.7 6.2 6.4 4.8Q6.1 3.3 5.9 2.3L5.7 1.4Z","#a996e8"]]},{"m":["swing",9.0,2.0,7.0,1.4,-1.68],"s":[["M7.8 2.4Q8.5 4.5 9 6Q9.5 7.4 9.7 8.7Q9.9 9.9 9.6 10.8Q9.3 11.7 8.7 12.7Q8 13.6 7.6 14.8Q7.2 15.9 7.4 17.2Q7.6 18.4 8.2 19.6Q8.7 20.7 9.1 21.5L9.5 22.2Q10.3 22.8 10.5 21.8L10.5 21.8Q9.9 20.2 9.5 19.1Q9.1 18 9 17Q8.8 16.1 9.2 15.3Q9.6 14.5 10.3 13.6Q11.1 12.6 11.6 11.4Q12.1 10.1 11.9 8.5Q11.7 6.9 11.3 5.4Q10.9 3.8 10.6 2.7L10.2 1.6Z","#8f78d8"]]},{"m":["bell",0.0,-4.0,0.0,2.8,0.0],"s":[["M-15 2.5C-15.5 -9 -8 -16.5 0 -16.5C8 -16.5 15.5 -9 15 2.5Q11.25 6.5 7.5 3Q3.75 6.5 0 3Q-3.75 6.5 -7.5 3Q-11.25 6.5 -15 2.5Z","#b9a6ee"]]}]},"moonjelly":{"root":null,"shiftY":-2.5,"box":[-18.5,-18.0,18.5,20.0],"parts":[{"m":["swing",-7.0,2.0,7.0,1.4,0.0],"s":[["M-9 1.1Q-9.6 2.8 -10 4.1Q-10.4 5.3 -10.6 6.8Q-10.7 8.2 -10.1 9.4Q-9.5 10.6 -8.7 11.3Q-7.9 12.1 -7.6 12.6Q-7.2 13.1 -7.4 13.9Q-7.5 14.8 -8 15.9Q-8.5 17 -8.8 17.8L-9.2 18.6Q-9 19.9 -7.8 19.4L-7.8 19.4Q-6.8 17.8 -6.2 16.7Q-5.5 15.5 -5.1 14.2Q-4.8 12.9 -5.2 11.7Q-5.6 10.5 -6.2 9.7Q-6.9 8.8 -7.1 8.3Q-7.3 7.8 -7.1 7.1Q-6.8 6.4 -6.3 5.4Q-5.8 4.4 -5.4 3.6L-5 2.9Z","#93a6e2"]]},{"m":["swing",-2.4,2.0,7.0,1.4,-0.56],"s":[["M-4.6 2.5Q-4 4.3 -3.7 5.5Q-3.4 6.7 -3.2 7.7Q-3.1 8.7 -3.3 9.4Q-3.5 10.2 -4.1 11.1Q-4.6 12 -4.9 13.2Q-5.2 14.4 -4.9 15.8Q-4.6 17.2 -4.1 18.6Q-3.5 19.9 -3.1 20.8L-2.7 21.8Q-1.6 22.5 -1.3 21.2L-1.3 21.2Q-1.8 19.3 -2.2 18Q-2.6 16.7 -2.7 15.6Q-2.8 14.6 -2.4 13.9Q-2.1 13.2 -1.4 12.4Q-0.8 11.6 -0.3 10.4Q0.3 9.3 0.3 7.8Q0.4 6.3 0.2 4.9Q0 3.5 -0.1 2.5L-0.2 1.5Z","#93a6e2"]]},{"m":["swing",2.4,2.0,7.0,1.4,-1.12],"s":[["M0.3 2.6Q1 4.4 1.4 5.7Q1.9 6.9 2.1 7.9Q2.3 8.8 2.1 9.5Q1.9 10.2 1.4 11.1Q0.9 12 0.5 13.2Q0.2 14.4 0.4 15.6Q0.6 16.9 1.1 18.1Q1.6 19.2 1.9 20L2.3 20.8Q3.4 21.5 3.7 20.2L3.7 20.2Q3.3 18.6 3 17.5Q2.7 16.4 2.7 15.5Q2.6 14.6 3 14Q3.3 13.3 4 12.5Q4.7 11.6 5.2 10.4Q5.7 9.2 5.6 7.7Q5.6 6.1 5.2 4.7Q4.9 3.3 4.7 2.3L4.5 1.4Z","#93a6e2"]]},{"m":["swing",7.0,2.0,7.0,1.4,-1.68],"s":[["M5 2.9Q5.8 4.4 6.3 5.4Q6.8 6.4 7 7.1Q7.3 7.9 7.1 8.4Q7 8.9 6.5 9.8Q5.9 10.6 5.6 11.8Q5.3 12.9 5.6 14.2Q5.9 15.5 6.4 16.6Q7 17.8 7.4 18.5L7.8 19.3Q8.9 20 9.2 18.7L9.2 18.7Q8.7 17.1 8.3 16Q7.9 14.8 7.8 14Q7.7 13.1 8.1 12.5Q8.4 12 9 11.2Q9.7 10.5 10.2 9.3Q10.7 8.1 10.6 6.7Q10.4 5.3 10 4.1Q9.6 2.8 9.3 2L9 1.1Z","#93a6e2"]]},{"m":["bell",0.0,-4.0,0.0,2.8,0.0],"s":[["M-18.5 1C-18.5 -9.5 -10 -15.5 0 -15.5C10 -15.5 18.5 -9.5 18.5 1Q15.4 4.6 12.3 1.5Q9.2 4.8 6.2 1.6Q3.1 5 0 1.7Q-3.1 5 -6.2 1.6Q-9.2 4.8 -12.3 1.5Q-15.4 4.6 -18.5 1Z","#c3d1f3"],["M-2.5 -11A2.5 2.5 0 1 0 2.5 -11A2.5 2.5 0 1 0 -2.5 -11Z","#a58fe0"],["M-6.9 -6.6A2.5 2.5 0 1 0 -1.9 -6.6A2.5 2.5 0 1 0 -6.9 -6.6Z","#a58fe0"],["M1.9 -6.6A2.5 2.5 0 1 0 6.9 -6.6A2.5 2.5 0 1 0 1.9 -6.6Z","#a58fe0"],["M-2.5 -2.2A2.5 2.5 0 1 0 2.5 -2.2A2.5 2.5 0 1 0 -2.5 -2.2Z","#a58fe0"]]}]},"cuttlefish":{"root":null,"shiftY":0.0,"box":[-23.4,-13.5,23.5,13.5],"parts":[{"m":["skirt",8.0,0.0,0.0,0.6,0.0],"s":[["M-5 -5C-2 -12 3 -9.5 6 -11.5C9 -13.5 12 -10 15 -11C18 -12 21 -8 22.5 -4.5C23.5 -2 23.5 2 22.5 4.5C21 8 18 12 15 11C12 10 9 13.5 6 11.5C3 9.5 -2 12 -5 5Z","#b57a4c"]]},{"m":["swing",-12.5,-3.0,6.0,1.4,0.0],"s":[["M-12.2 -4.7Q-14.8 -4.8 -16.4 -4.9Q-18 -4.9 -19.4 -4.6Q-20.8 -4.3 -21.7 -4L-22.7 -3.6Q-23.4 -2.9 -22.5 -2.6L-22.5 -2.6Q-20.5 -2.7 -19.3 -2.7Q-18 -2.7 -16.6 -2.4Q-15.2 -2 -14 -1.7L-12.8 -1.3Z","#d9a273"]]},{"m":["swing",-12.5,-1.0,6.0,1.4,-0.35],"s":[["M-12.6 -2.7Q-15.1 -2.3 -16.6 -2Q-18.2 -1.7 -19.6 -1.1Q-20.9 -0.5 -21.9 0L-22.8 0.6Q-23.3 1.4 -22.4 1.6L-22.4 1.6Q-20.4 1.1 -19.1 0.8Q-17.8 0.5 -16.3 0.5Q-14.9 0.5 -13.6 0.6L-12.4 0.7Z","#d9a273"]]},{"m":["swing",-12.5,1.0,6.0,1.4,-0.7],"s":[["M-12.9 -0.6Q-15.4 0.3 -16.9 0.9Q-18.4 1.6 -19.8 2.4Q-21.1 3.3 -22 4.1L-22.9 4.8Q-23.2 5.7 -22.3 5.8L-22.3 5.8Q-20.2 4.8 -18.9 4.2Q-17.6 3.6 -16.1 3.3Q-14.6 3 -13.3 2.8L-12.1 2.6Z","#d9a273"]]},{"m":["swing",-12.5,3.0,6.0,1.4,-1.05],"s":[["M-13.2 1.5Q-15.6 2.9 -17.1 3.9Q-18.6 4.9 -19.9 6Q-21.2 7.2 -22.1 8.1L-23 9.1Q-23.2 10 -22.2 9.9L-22.2 9.9Q-20.1 8.5 -18.8 7.6Q-17.4 6.7 -15.9 6.1Q-14.3 5.4 -13 5L-11.8 4.5Z","#d9a273"]]},{"m":null,"s":[["M-15.9 0C-15.9 -2.14 -14.68 -4.12 -12.7 -5.2C-10.72 -6.27 -8.28 -6.27 -6.3 -5.2C-4.32 -4.12 -3.1 -2.14 -3.1 0C-3.1 2.14 -4.32 4.12 -6.3 5.2C-8.28 6.27 -10.72 6.27 -12.7 5.2C-14.68 4.12 -15.9 2.14 -15.9 0ZM-6 0C-6 -6 1 -9 8 -9C16 -9 21.5 -5 21.5 0C21.5 5 16 9 8 9C1 9 -6 6 -6 0Z","#d9a273"],["M8 -9C16 -9 21.5 -5 21.5 0C21.5 5 16 9 8 9C13 6 14.5 3 14.5 0C14.5 -3 13 -6 8 -9Z","#c48d5e"],["M-11.5 -0.6A1.7 1.7 0 1 0 -8.1 -0.6A1.7 1.7 0 1 0 -11.5 -0.6Z","#241704"]]}]},"whale":{"root":null,"shiftY":0.0,"box":[-23.0,-16.6,24.0,13.6],"parts":[{"m":["swing",20.4,-5.0,10.0,4.0,0.0],"s":[["M19.5 -4.6C17 -8 14 -11.6 11.6 -12.6C15 -14.6 18.6 -13.6 20.4 -10.6C21 -13 22.2 -15.4 23.6 -16.6C24 -12.6 23 -8 21.6 -4.4Z","#2f5a80"]]},{"m":null,"s":[["M-23 1.5C-22.5 -4 -16 -7.6 -8 -8C1 -8.5 9 -6 14 -2.5C16.5 -0.8 18 -3 19 -6L21.5 -5C21 0 16 5 8 7C-1 9.4 -14 10 -20 7C-22.5 5.6 -23 3.6 -23 1.5Z","#3f73a0"],["M-22.8 2.8C-17 5.2 -11.5 4.2 -7.6 1.4C-4 4 2 5 8 6.8C-1 9.2 -14 9.8 -20 7C-21.8 6 -22.6 4.4 -22.8 2.8Z","#a9cbe2"]]},{"m":["swing",-2.5,5.6,6.0,4.0,-1.2],"s":[["M-5 5.6C-3.4 9.6 0 12.8 4.4 13.6C3 10.4 1.6 7.6 0.2 5.4Z","#2f5a80"]]},{"m":null,"s":[["M-10.7 -0.4A1.3 1.3 0 1 0 -8.1 -0.4A1.3 1.3 0 1 0 -10.7 -0.4Z","#0b1a24"]]}]}};

  var PI = Math.PI, sin = Math.sin, cos = Math.cos, floor = Math.floor, min = Math.min, max = Math.max;

  /** Clamped piecewise-linear interpolation (Reanimated's interpolate with CLAMP). */
  function band(v, input, output) {
    if (v <= input[0]) return output[0];
    for (var k = 1; k < input.length; k++) if (v <= input[k]) {
      var span = input[k] - input[k - 1];
      if (span === 0) return output[k];
      return output[k - 1] + (output[k] - output[k - 1]) * (v - input[k - 1]) / span;
    }
    return output[output.length - 1];
  }
  function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }
  function rgbOf(hex) { var v = parseInt(hex.slice(1), 16); return [v >> 16 & 255, v >> 8 & 255, v & 255]; }
  function rgba(c, a) { return 'rgba(' + c[0] + ',' + c[1] + ',' + c[2] + ',' + a + ')'; }

  /** Reanimated's interpolateColor in RGB: blended in linear light (gamma 2.2). */
  function Ramp(stops, hexes) {
    var ch = [0, 1, 2].map(function (i) { return hexes.map(function (h) { return Math.pow(rgbOf(h)[i] / 255, 2.2); }); });
    this.at = function (v) { return ch.map(function (c) { return Math.round(Math.pow(band(v, stops, c), 1 / 2.2) * 255); }); };
  }

  // MARK: Layer data (DiveScene's tables, unchanged)

  var gradTop = new Ramp([0, 0.2, 0.4, 0.62, 1], ['#57a6db', '#6db4dd', '#2c86a0', '#0a3648', '#040d16']);
  var RAY = '#d4f0ff';
  var RAY_Q = 0.5; // pixels per point in the rays' cached blur
  var SKY_PARALLAX = 9, SEA_PARALLAX = 8, WIND_PARALLAX = 3, SUN_X = 0.86;

  function cloud(y, s, op, speed, phase) { return { y: y, s: s, op: op, speed: speed, phase: phase }; }
  var clouds = [cloud(0.13, 1.15, 0.95, 0.006, 40), cloud(0.23, 0.85, 0.8, 0.009, 260), cloud(0.31, 1.35, 0.6, 0.004, 520), cloud(0.09, 0.7, 0.75, 0.011, 700)];
  var cloudPath = new Path2D('M0 22L10 8L26 2L40 9L54 0L70 7L84 22Z');
  var birds = [{ y: 0.18, size: 11, speed: 0.05, phase: 0 }, { y: 0.22, size: 8, speed: 0.06, phase: 180 }, { y: 0.15, size: 9, speed: 0.045, phase: 420 }];
  function wind(y, len, w, speed, phase, op) { return { y: y, len: len, w: w, speed: speed, phase: phase, op: op }; }
  var winds = [wind(0.42, 90, 2, 0.09, 0, 0.5), wind(0.55, 130, 2.5, 0.12, 200, 0.4), wind(0.68, 70, 1.5, 0.1, 420, 0.45), wind(0.48, 110, 2, 0.14, 640, 0.35), wind(0.78, 80, 1.5, 0.11, 300, 0.4)];
  var rays = [[-1.15, 42, 0.0007, 0], [-0.7, 34, 0.0009, 1.5], [-0.35, 30, 0.0006, 3], [0.05, 46, 0.001, 4.5], [0.4, 28, 0.0011, 2.2]]
    .map(function (r) { return { spread: r[0], w: r[1], sway: r[2], phase: r[3] }; });

  /** A creature that crosses the screen through its depth band `appear` [in0, in1, out0, out1]. */
  function sw(o) {
    o.x = o.x || 0; o.y = o.y || 0; o.speed = o.speed || 0; o.dir = o.dir || 1; o.drift = o.drift || 0;
    o.center = (o.appear[1] + o.appear[2]) / 2;
    return o;
  }
  var fish = [
    sw({ y: 0.5, size: 24, speed: 0.03, dir: 1, phase: 0, color: '#ffb15a', appear: [0.18, 0.26, 0.4, 0.5] }),
    sw({ y: 0.58, size: 17, speed: 0.045, dir: -1, phase: 120, color: '#ffd27a', appear: [0.22, 0.3, 0.46, 0.56] }),
    sw({ y: 0.44, size: 14, speed: 0.06, dir: 1, phase: 300, color: '#7fe3f0', appear: [0.26, 0.36, 0.52, 0.62] }),
    sw({ y: 0.62, size: 12, speed: 0.07, dir: -1, phase: 900, color: '#9fe8b0', appear: [0.3, 0.4, 0.56, 0.66] }),
    sw({ y: 0.52, size: 20, speed: 0.028, dir: 1, phase: 220, color: '#5aa0b8', appear: [0.38, 0.5, 0.66, 0.78] }),
    sw({ y: 0.58, size: 30, speed: 0.022, dir: -1, phase: 80, color: '#3f6f86', appear: [0.55, 0.68, 0.9, 1] }),
    sw({ y: 0.54, size: 20, speed: 0.035, dir: 1, phase: 500, color: '#2f5a72', appear: [0.6, 0.72, 0.92, 1] }),
    sw({ y: 0.6, size: 16, speed: 0.05, dir: -1, phase: 640, color: '#456f88', appear: [0.64, 0.76, 0.94, 1] }),
  ];
  /** The four bright shallow fish and the mid one, as rigs with their haze (the three deep fish stay silhouettes). */
  var reefFish = [['clownfish', 0.1], ['butterflyfish', 0.2], ['parrotfish', 0.3], ['butterflyfish', 0.4], ['lanternfish', 0.5]];
  var dolphins = [
    sw({ y: 0.42, size: 74, speed: 0.06, dir: 1, phase: 60, appear: [0.14, 0.18, 0.34, 0.44] }),
    sw({ y: 0.52, size: 56, speed: 0.055, dir: 1, phase: 520, appear: [0.16, 0.22, 0.38, 0.48] }),
  ];
  var whale = sw({ y: 0.52, size: 0.42, speed: 0.006, dir: 1, phase: 120, appear: [0.72, 0.82, 0.94, 1] });
  var turtle = sw({ y: 0.5, size: 58, speed: 0.016, dir: 1, phase: 90, appear: [0.28, 0.38, 0.54, 0.64] });
  var manta = sw({ y: 0.52, size: 0.36, speed: 0.011, dir: -1, phase: 45, appear: [0.44, 0.56, 0.72, 0.84] });
  var squid = sw({ y: 0.56, size: 30, speed: 0.02, dir: 1, phase: 210, appear: [0.5, 0.6, 0.76, 0.86] });
  var angler = sw({ y: 0.5, size: 54, speed: 0.009, dir: -1, phase: 130, appear: [0.78, 0.87, 0.96, 1] });
  var shoals = [
    sw({ y: 0.48, size: 10, speed: 0.022, dir: 1, phase: 0, color: 'rgba(178,226,240,0.9)', appear: [0.4, 0.52, 0.68, 0.8] }),
    sw({ y: 0.62, size: 8, speed: 0.03, dir: -1, phase: 400, color: 'rgba(150,210,228,0.8)', appear: [0.46, 0.58, 0.74, 0.86] }),
  ];
  var lanterns = sw({ y: 0.54, size: 9, speed: 0.026, dir: -1, phase: 340, appear: [0.62, 0.72, 0.88, 0.96] });
  var baitBall = sw({ x: 0.5, y: 0.5, size: 7, speed: 0.0011, phase: 0, appear: [0.32, 0.44, 0.6, 0.7] });
  var jellies = [
    sw({ x: 0.25, size: 46, phase: 0, drift: 0.0009, color: 'rgba(184,150,232,0.5)', appear: [0.42, 0.55, 0.72, 0.85] }),
    sw({ x: 0.72, size: 34, phase: 2, drift: 0.0011, color: 'rgba(150,202,236,0.5)', appear: [0.5, 0.62, 0.8, 0.92] }),
    sw({ x: 0.5, size: 56, phase: 4, drift: 0.0007, color: 'rgba(202,160,224,0.42)', appear: [0.56, 0.68, 0.86, 0.97] }),
  ];
  var combJellies = [
    sw({ x: 0.3, y: 0.46, size: 36, phase: 1.2, drift: 0.0008, appear: [0.52, 0.62, 0.78, 0.88] }),
    sw({ x: 0.76, y: 0.56, size: 27, phase: 4.4, drift: 0.001, appear: [0.58, 0.68, 0.84, 0.94] }),
  ];
  var siphonophore = sw({ x: 0.66, size: 120, phase: 3.1, drift: 0.0006, appear: [0.68, 0.78, 0.93, 1] });

  var shoalOffsets = [[0, 0], [16, -8], [30, 4], [44, -6], [12, 12], [28, -14], [50, 8], [60, -4], [8, -18], [40, 16], [56, -16], [20, 20], [68, 6], [36, -2]];
  var lanternOffsets = [[0, 0], [18, -10], [34, 3], [12, 12], [30, -20], [48, -7], [44, 13]];
  var combRows = [-0.66, -0.22, 0.22, 0.66];
  var combColors = ['#ff9ed2', '#9ff2ff', '#ffe9a6'];
  var bubbles = [[0.2, 3, 0.03, 10, 0], [0.35, 2, 0.045, 8, 300], [0.5, 4, 0.025, 14, 600], [0.62, 2.5, 0.05, 9, 150], [0.78, 3.5, 0.035, 12, 450],
    [0.28, 2, 0.055, 7, 800], [0.7, 3, 0.03, 11, 950], [0.45, 2.5, 0.042, 9, 1100], [0.86, 2, 0.048, 8, 260], [0.15, 3, 0.033, 13, 720]];
  // Bioluminescent plankton and marine snow, generated as in 1.0: (x, y, r, phase, tw) and (fx, r, speed, phase, wob).
  var glow = [], snow = [];
  for (var i = 0; i < 16; i++) glow.push([(i * 0.0417 + 0.05) % 1, (i * 0.137 + 0.08) % 1, 1.2 + (i % 3) * 0.9, i * 0.9, 0.0016 + (i % 4) * 0.0008]);
  for (i = 0; i < 18; i++) snow.push([(i * 0.053 + 0.03) % 1, 0.8 + (i % 3) * 0.5, 0.008 + (i % 5) * 0.005, i * 137, 5 + (i % 4) * 4]);

  // Rig shapes as Path2D, built once.
  var clipPaths = {};
  Object.keys(CLIPS).forEach(function (k) { clipPaths[k] = new Path2D(CLIPS[k]); });
  Object.keys(RIGS).forEach(function (k) {
    RIGS[k].parts.forEach(function (p) {
      p.s = p.s.map(function (s) { return { path: new Path2D(s[0]), color: s[1], clip: s[2] ? clipPaths[s[2]] : null, stroke: s[3] || 0 }; });
    });
  });

  // Fixed-size silhouettes, built once.
  var deepFishPaths = {};
  function deepFish(s) {
    if (deepFishPaths[s]) return deepFishPaths[s];
    var body = new Path2D();
    body.ellipse(0, 0, s * 0.5, s * 0.3, 0, 0, 2 * PI);
    body.moveTo(-s * 0.05, -s * 0.26); body.lineTo(s * 0.14, -s * 0.52); body.lineTo(s * 0.26, -s * 0.24); body.closePath(); // dorsal fin
    var tail = new Path2D('M' + (-s * 0.4) + ' 0L' + (-s * 0.85) + ' ' + (-s * 0.34) + 'L' + (-s * 0.64) + ' 0L' + (-s * 0.85) + ' ' + (s * 0.34) + 'Z'); // forked
    return (deepFishPaths[s] = { body: body, tail: tail });
  }
  var A = angler.size;
  // An open mouth: upper jaw tip (0.58, -0.06), corner (0.28, 0.07), jutting lower jaw (0.64, 0.24).
  var anglerBody = new Path2D(['M', A * 0.58, -A * 0.06, 'Q', A * 0.2, -A * 0.46, -A * 0.16, -A * 0.36, 'Q', -A * 0.52, -A * 0.22, -A * 0.66, -A * 0.02,
    'L', -A * 0.66, A * 0.06, 'Q', -A * 0.3, A * 0.4, A * 0.12, A * 0.34, 'Q', A * 0.42, A * 0.31, A * 0.64, A * 0.24, 'L', A * 0.28, A * 0.07, 'Z'].join(' '));
  // Fangs rooted on each jaw, pointing into the gape and interlocking.
  var anglerTeeth = new Path2D([[0.38, 0.027, 0.44, 0.001, 0.41, 0.099], [0.48, -0.017, 0.54, -0.043, 0.51, 0.055],
    [0.43, 0.141, 0.49, 0.169, 0.46, 0.07], [0.53, 0.188, 0.59, 0.216, 0.56, 0.117]]
    .map(function (v) { return 'M' + v[0] * A + ' ' + v[1] * A + 'L' + v[2] * A + ' ' + v[3] * A + 'L' + v[4] * A + ' ' + v[5] * A + 'Z'; }).join(''));
  var anglerTail = new Path2D(['M', -A * 0.6, -A * 0.07, 'L', -A * 0.9, -A * 0.2, 'Q', -A * 0.8, 0, -A * 0.9, A * 0.2, 'L', -A * 0.6, A * 0.11, 'Z'].join(' '));
  var anglerLx = A * 0.52, anglerLy = -A * 0.56;
  var anglerRod = new Path2D(['M', A * 0.14, -A * 0.32, 'Q', A * 0.3, -A * 0.72, anglerLx, anglerLy].join(' ')); // rooted in the head

  var VARY_Y = [0, 0.07, -0.06, 0.04]; // each strip's copy sits a little higher or lower

  function create(canvas) {
    var ctx = canvas.getContext('2d');
    var scratch = document.createElement('canvas'), sctx = scratch.getContext('2d');
    var c = ctx;              // the context being drawn into (the main canvas, or the scratch layer)
    var W = 0, H = 0, S = 1, P = 1, dpr = 1, n = 1, wRef = 390, kSky = 1;
    var tSwell = 0;
    var t = 0, d = 0, m = 1, wy = 0, ds = 0, water = [0, 0, 0];
    var sprites = null, rayImgs = null, rayLayer = document.createElement('canvas');

    // MARK: Pre-rendered blur

    /** A soft copy of `paint`'s shape, blurred by σ (points), q pixels per point; drawn centred on (0, 0). */
    function blurSprite(r, sigma, color, q, paint) {
      var pad = r + sigma * 3 + 2;
      var cv = document.createElement('canvas');
      cv.width = cv.height = Math.ceil(pad * 2 * q);
      var g = cv.getContext('2d');
      var off = cv.width + 64; // the shape sits off the canvas: only its shadow lands
      g.shadowColor = color;
      g.shadowBlur = 2 * sigma * q; // the spec's σ is half of shadowBlur, in pixels
      g.shadowOffsetX = off;
      g.setTransform(q, 0, 0, q, pad * q - off, pad * q);
      g.fillStyle = '#000';
      paint(g);
      return { cv: cv, half: pad };
    }
    function softCircle(r, sigma, color) {
      return blurSprite(r, sigma, color, sigma > 10 ? P / 2 : P, function (g) { g.beginPath(); g.arc(0, 0, r, 0, 2 * PI); g.fill(); });
    }
    function drawSprite(sp, x, y) { c.drawImage(sp.cv, x - sp.half, y - sp.half, sp.half * 2, sp.half * 2); }

    function buildSprites() {
      var k = kSky;
      sprites = {
        blobs: [softCircle(7 * k, 5 * k, 'rgba(255,255,255,0.7)'), softCircle(9 * k, 6 * k, 'rgba(255,255,255,0.7)'), softCircle(6 * k, 5 * k, 'rgba(255,255,255,0.7)')],
        sunGlow: softCircle(11 * k, 7 * k, '#fff6d8'),
        jelly: jellies.map(function (j) { return softCircle(j.size * 0.6, j.size * 0.3, j.color); }),
        comb: combJellies.map(function (cj) {
          var s = cj.size;
          return blurSprite(s * 0.62, 3, 'rgba(190,222,236,0.14)', P, function (g) { g.beginPath(); g.ellipse(0, 0, s * 0.5, s * 0.62, 0, 0, 2 * PI); g.fill(); });
        }),
        lure: softCircle(8, 10, '#aef2ff'),
      };
    }

    /** Each ray blurred once per screen size, at half a pixel per point (σ 20 leaves nothing finer). A wider screen
     *  widens the shafts with it, so they light it as they light a phone. */
    function buildRays() {
      var rk = clamp(W / 390, 1, 3), pad = 60;
      rayImgs = rays.map(function (r) {
        var sx = W * SUN_X, topX = sx + r.spread * W * 0.12, botX = sx + r.spread * W * 0.85, rw = r.w * rk;
        var left = min(topX - rw * 0.4, botX - rw * 1.1) - pad, right = max(topX + rw * 0.4, botX + rw * 1.1) + pad;
        var top = -40 - pad, bottom = H + pad;
        var cv = document.createElement('canvas');
        cv.width = Math.ceil((right - left) * RAY_Q); cv.height = Math.ceil((bottom - top) * RAY_Q);
        var g = cv.getContext('2d'), off = cv.width + 64;
        g.shadowColor = RAY; g.shadowBlur = 2 * 20 * RAY_Q; g.shadowOffsetX = off;
        g.setTransform(RAY_Q, 0, 0, RAY_Q, -left * RAY_Q - off, -top * RAY_Q);
        g.beginPath(); g.moveTo(topX - rw * 0.4, -40); g.lineTo(topX + rw * 0.4, -40); g.lineTo(botX + rw * 1.1, H); g.lineTo(botX - rw * 1.1, H); g.closePath();
        g.fillStyle = '#000'; g.fill();
        return { cv: cv, left: left, top: top };
      });
      rayLayer.width = Math.ceil(W * RAY_Q);
      rayLayer.height = Math.ceil(H * RAY_Q);
    }

    function resize(cssW, cssH, ratio) {
      dpr = ratio || 1;
      canvas.width = Math.max(1, Math.round(cssW * dpr));
      canvas.height = Math.max(1, Math.round(cssH * dpr));
      S = clamp(min(cssH / 620, cssW / 390), 1, 1.6);
      P = S * dpr;
      W = cssW / S; H = cssH / S;
      n = clamp(Math.round(W / 480), 1, 4);
      wRef = min(W, H * 0.6);
      kSky = wRef / 112;
      buildSprites();
      buildRays();
    }

    // MARK: Drawing helpers

    /** Draws at op as one composite, so overlapping parts never show through each other while fading. `haze` mixes
     *  what was drawn toward the water's colour (only where the creature is: the background is untouched). */
    function layered(op, l, tp, r, b, haze, body) {
      if (op <= 0) return;
      var x0 = max(0, floor(l * P)), y0 = max(0, floor(tp * P));
      var sw = min(canvas.width, Math.ceil(r * P)) - x0, sh = min(canvas.height, Math.ceil(b * P)) - y0; // only what is on screen
      if (sw <= 0 || sh <= 0) return;
      if (scratch.width < sw || scratch.height < sh) { scratch.width = max(scratch.width, sw); scratch.height = max(scratch.height, sh); }
      sctx.setTransform(1, 0, 0, 1, 0, 0);
      sctx.globalAlpha = 1;
      sctx.clearRect(0, 0, sw, sh);
      sctx.setTransform(P, 0, 0, P, -x0, -y0);
      var prev = c;
      c = sctx;
      sctx.save(); body(); sctx.restore();
      c = prev;
      if (haze > 0) {
        sctx.setTransform(1, 0, 0, 1, 0, 0);
        sctx.globalCompositeOperation = 'source-atop';
        sctx.fillStyle = rgba(water, haze);
        sctx.fillRect(0, 0, sw, sh);
        sctx.globalCompositeOperation = 'source-over';
      }
      ctx.save();
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.globalAlpha = op;
      ctx.drawImage(scratch, 0, 0, sw, sh, x0, y0, sw, sh);
      ctx.restore();
    }

    /** Opens a group: opacity, then translate, scale, rotate. Close it with c.restore(). */
    function group(op, x, y, sx, sy, rot) {
      c.save();
      c.globalAlpha *= op;
      c.translate(x || 0, y || 0);
      if ((sx != null && sx !== 1) || (sy != null && sy !== 1)) c.scale(sx == null ? 1 : sx, sy == null ? 1 : sy);
      if (rot) c.rotate(rot);
    }
    function oval(x, y, w, h) { c.moveTo(x + w, y + h / 2); c.ellipse(x + w / 2, y + h / 2, w / 2, h / 2, 0, 0, 2 * PI); }
    function circle(x, y, r, color) { c.fillStyle = color; c.beginPath(); c.arc(x, y, r, 0, 2 * PI); c.fill(); }
    function strokeNow(color, width, round) { c.strokeStyle = color; c.lineWidth = width; c.lineCap = round ? 'round' : 'butt'; c.stroke(); }

    /** Parallax for creatures: centred at cfg.y in the middle of their band. */
    function rise(s, k) { return (s.center - d) * H * (k || SEA_PARALLAX) * m; }
    /** x of a creature crossing the screen; copy j of n rides evenly behind the first. */
    function crossX(s, phaseK, margin, size, j) {
      var span = W + size * margin * 2;
      var p = (t * s.speed + s.phase * phaseK + span * j / n) % span;
      return s.dir > 0 ? p - size * margin : W - p + size * margin;
    }
    /** x of a creature anchored at fraction fx of the screen, copy j in strip j. */
    function stripX(fx, j) { return W * (j + fx) / n; }

    // MARK: Rigged swimmers

    function frac(v) { return v - floor(v); }
    function ease(v) { return (1 - cos(PI * v)) / 2; }

    /** Where a part is at `clock` seconds: sine-eased, around its pivot. `amp` scales the gesture. */
    function rigT(mo, clock, amp) {
      var px = mo[1], py = mo[2], a = mo[3] * amp * PI / 180, T = mo[4], tau = clock - mo[5], u;
      c.translate(px, py);
      switch (mo[0]) {
        case 'swing': c.rotate(-a * cos(PI * tau / T)); break;
        case 'stroke': // out in 42% of the cycle, back in the rest
          u = frac(tau / (T * 2));
          c.rotate(a * (u < 0.42 ? -cos(PI * u / 0.42) : cos(PI * (u - 0.42) / 0.58)));
          break;
        case 'skew': c.transform(1, Math.tan(-a * cos(PI * tau / T)), 0, 1, 0, 0); break;
        case 'bell':
          u = frac(tau / T);
          var e = (u < 0.3 ? ease(u / 0.3) : 1 - ease((u - 0.3) / 0.7)) * amp;
          c.scale(1 - 0.12 * e, 1 + 0.07 * e);
          break;
        case 'skirt': c.scale(1, 1 + (0.05 - 0.19 * ease(tau / T)) * amp); break;
      }
      c.translate(-px, -py);
    }

    /** A rigged creature at (x, y), k points per art unit, facing the way it moves (the art faces left). Its parts move
     *  on `clock` (seconds; the scene's own by default). `haze` mixes it toward the water. */
    function drawRig(name, x, y, k, dir, op, haze, clock, rot) {
      var rig = RIGS[name], clk = clock == null ? t / 1000 : clock, a = min(m, 1);
      // Its layer: the art's box, 6 units roomier for the moving parts, turned with it, on screen.
      var bx = rig.box, l = Infinity, tp = Infinity, r = -Infinity, b = -Infinity, cr = cos(rot || 0), sr = sin(rot || 0);
      for (var q = 0; q < 4; q++) {
        var ax = (q & 1 ? bx[2] + 6 : bx[0] - 6), ay = (q & 2 ? bx[3] + 6 : bx[1] - 6);
        var px = x - dir * k * (ax * cr - ay * sr), py = y + k * (ax * sr + ay * cr);
        l = min(l, px); r = max(r, px); tp = min(tp, py); b = max(b, py);
      }
      layered(op, l, tp, r, b, haze || 0, function () {
        c.translate(x, y);
        c.scale(-dir * k, k);
        if (rot) c.rotate(rot);
        if (rig.shiftY) c.translate(0, rig.shiftY);
        if (rig.root) rigT(rig.root, clk, a);
        for (var pi = 0; pi < rig.parts.length; pi++) {
          var part = rig.parts[pi];
          c.save();
          if (part.m) rigT(part.m, clk, a);
          for (var si = 0; si < part.s.length; si++) {
            var s = part.s[si];
            if (s.clip) { c.save(); c.clip(s.clip); }
            if (s.stroke > 0) { c.strokeStyle = s.color; c.lineWidth = s.stroke; c.lineCap = 'round'; c.stroke(s.path); }
            else { c.fillStyle = s.color; c.fill(s.path); }
            if (s.clip) c.restore();
          }
          c.restore();
        }
      });
    }

    // MARK: Sky (Sunlit's own, as its picker card draws it), above the page's waterline

    function dressing() {
      var op = band(ds, [0, 0.25, 0.4], [1, 1, 0]), sy = wy;
      if (op <= 0 || sy <= 0) return;
      var k = kSky, drift = sin(t * 0.00004) * W * 0.03; // clouds drift a little
      function y(fy) { return fy * 112 / 74 * sy; }
      group(op);
      var g = c.createLinearGradient(0, 0, 0, sy + 10);
      g.addColorStop(0, '#5aa9d6'); g.addColorStop(0.55, '#a8d4ec'); g.addColorStop(1, '#d6eaf2');
      c.fillStyle = g;
      c.fillRect(0, 0, W, sy + 24);
      drawSprite(sprites.blobs[0], W * 0.24 + drift, y(0.38));
      drawSprite(sprites.blobs[1], W * 0.33 + drift, y(0.36));
      drawSprite(sprites.blobs[2], W * 0.62 + drift, y(0.14));
      drawSprite(sprites.sunGlow, W * 0.76, y(0.2));
      circle(W * 0.76, y(0.2), 6 * k, '#fff6d8');
      c.restore();
    }

    function cloudLayer(cfg, j) {
      var op = band(ds, [0, 0.22, 0.4], [cfg.op, cfg.op, 0]);
      if (op <= 0) return;
      var span = W + 280, x = (t * cfg.speed + cfg.phase + span * j / n) % span - 220;
      group(op, x, H * cfg.y - ds * H * SKY_PARALLAX * m, cfg.s, cfg.s);
      c.fillStyle = '#fff'; c.fill(cloudPath);
      c.strokeStyle = 'rgba(180,210,230,0.5)'; c.lineWidth = 1; c.lineCap = 'butt'; c.stroke(cloudPath);
      c.restore();
    }

    function bird(cfg, j) {
      var op = band(ds, [0, 0.18, 0.32], [0.75, 0.75, 0]);
      if (op <= 0) return;
      var ph = cfg.phase + j * 97, flap = 5 + sin(t * 0.008 + ph) * 4, s = cfg.size, span = W + 80;
      var x = (t * cfg.speed + cfg.phase * 3 + span * j / n) % span - 40;
      var y = H * (cfg.y + VARY_Y[j] * 0.5) - ds * H * SKY_PARALLAX * m + sin(t * 0.001 + ph) * 10;
      group(op, x, y);
      c.beginPath(); c.moveTo(-s, 0); c.quadraticCurveTo(-s * 0.4, -flap, 0, 0); c.quadraticCurveTo(s * 0.4, -flap, s, 0);
      c.lineJoin = 'round'; strokeNow('#26435c', 2, true); c.lineJoin = 'miter';
      c.restore();
    }

    function windLayer(cfg, j) {
      var op = band(ds, [0, 0.14, 0.28], [cfg.op, cfg.op, 0]);
      if (op <= 0) return;
      var span = W + cfg.len + 140, x = (t * cfg.speed + cfg.phase + span * j / n) % span - cfg.len - 70;
      var y = H * cfg.y - ds * H * WIND_PARALLAX * m;
      // A travelling ripple along the streak: the whole gust serpents.
      group(op, x, y);
      c.beginPath();
      for (var i = 0; i <= 12; i++) {
        var fx = i / 12, yy = sin(fx * PI * 1.6 + t * 0.0035 + cfg.phase) * 1.3;
        if (i === 0) c.moveTo(fx * cfg.len, yy); else c.lineTo(fx * cfg.len, yy);
      }
      strokeNow('rgba(255,255,255,0.55)', cfg.w, true);
      c.restore();
    }

    // MARK: Surface (DiveScene.surface): three swells, each two summed sines, one wavelength per phone width
    // (390 pt) like on the iPhone; the page draws the foam on the front swell's edge with the same function.
    function swellWave(fx, amp, freq, phase, speed) {
      return sin(fx * PI * freq + tSwell * speed + phase) * amp + sin(fx * PI * freq * 0.5 - tSwell * speed * 0.7 + phase) * amp * 0.45;
    }
    function swellPath(y, amp, freq, phase, speed) {
      var p = new Path2D(), N = Math.max(42, Math.ceil(W / 9));
      for (var i = 0; i <= N; i++) {
        var x = i / N * W, yy = y + swellWave(x / 390, amp, freq, phase, speed);
        if (i === 0) p.moveTo(x, yy); else p.lineTo(x, yy);
      }
      p.lineTo(W, H); p.lineTo(0, H); p.closePath();
      return p;
    }
    function surfaceLayer() {
      var op = clamp((wy + H * 0.3) / (H * 0.3), 0, 1);
      if (op <= 0 || wy > H + 40) return;
      ctx.save();
      ctx.globalAlpha = op;
      ctx.fillStyle = 'rgba(127,224,238,0.35)'; ctx.fill(swellPath(wy - 10, 8, 2.0, 0, 0.0012));
      ctx.fillStyle = 'rgba(47,143,168,0.9)'; ctx.fill(swellPath(wy - 2, 7, 1.6, 1.3, 0.0016));
      var g = ctx.createLinearGradient(0, wy, 0, H);
      g.addColorStop(0, '#2f8fa8'); g.addColorStop(0.45, '#14526b'); g.addColorStop(1, '#072435');
      ctx.fillStyle = g; ctx.fill(swellPath(wy + 6, 9, 2.2, 2.4, 0.0019));
      ctx.restore();
    }

    // MARK: Open water

    /** The rays meet in one screen-sized layer at their own half a pixel per point (they are σ 20 soft, so it loses
     *  nothing), then reach the screen in one stretch: five full-screen blits were most of a software frame. */
    function godRays() {
      var op = band(d, [0.26, 0.42, 0.6, 0.76], [0, 1, 0.4, 0]);
      if (op <= 0) return;
      var g = rayLayer.getContext('2d');
      g.setTransform(1, 0, 0, 1, 0, 0);
      g.globalAlpha = 1;
      g.clearRect(0, 0, rayLayer.width, rayLayer.height);
      for (var i = 0; i < rays.length; i++) {
        var r = rays[i], img = rayImgs[i];
        var beam = 0.1 + 0.14 * (0.5 + 0.5 * sin(t * 0.0009 + r.phase * 2));
        var sway = sin(t * r.sway + r.phase) * 26;
        g.globalAlpha = op * beam;
        g.drawImage(img.cv, (img.left + sway) * RAY_Q, img.top * RAY_Q);
      }
      c.drawImage(rayLayer, 0, 0, rayLayer.width / RAY_Q, rayLayer.height / RAY_Q);
    }

    // A whale and her calf drifting through the abyss.
    function whaleLayer() {
      var cfg = whale, op = band(d, cfg.appear, [0, 0.9, 0.9, 0]);
      if (op <= 0) return;
      var s = wRef * cfg.size, span = W + s * 3.2, prog = (t * cfg.speed + cfg.phase) % span;
      var x = cfg.dir > 0 ? prog - s * 1.6 : W - prog + s * 1.6;
      var y = H * cfg.y + rise(cfg, 3) + sin(t * 0.0006 + cfg.phase) * 12;
      // The calf swims behind and above, beating faster (2.4 s against 4).
      drawRig('whale', x - cfg.dir * s * 0.5, y - s * 0.62 + sin(t * 0.0006 + cfg.phase - 1.5) * 4, s / 68, cfg.dir, op * 0.9, 0.7, t / 1000 * 1.67);
      drawRig('whale', x, y, s / 27, cfg.dir, op, 0.7);
    }

    // A manta ray gliding across the twilight boundary.
    function mantaLayer() {
      var cfg = manta, op = band(d, cfg.appear, [0, 0.9, 0.9, 0]);
      if (op <= 0) return;
      var s = wRef * cfg.size, span = W + s * 3, prog = (t * cfg.speed + cfg.phase * 8) % span;
      var x = cfg.dir > 0 ? prog - s * 1.5 : W - prog + s * 1.5;
      var y = H * cfg.y + rise(cfg, 4) + sin(t * 0.0008 + cfg.phase) * 14;
      // Seen from above: banked toward the way it glides.
      drawRig('manta', x, y, s * 0.0255, cfg.dir, op, 0.3, null, -0.6);
    }

    // Fish drift up as you descend; bright reef fish in the shallows, dark ones deep.
    function fishLayer(cfg, i, j) {
      var op = band(d, cfg.appear, [0, 1, 1, 0]);
      if (op <= 0) return;
      var s = cfg.size, ph = cfg.phase + j * 1.7, x = crossX(cfg, 1, 1.5, s, j);
      var y = H * (cfg.y + VARY_Y[j]) + rise(cfg) + sin(t * 0.002 + ph) * 7;
      if (i < reefFish.length) {
        drawRig(reefFish[i][0], x, y, s / 32, cfg.dir, op, reefFish[i][1], t / 1000 + cfg.phase * 0.37 + j * 0.31);
        return;
      }
      // The deep ones stay silhouettes, with a tail that beats at its joint.
      var p = deepFish(s);
      layered(op, x - s, y - s, x + s, y + s, 0, function () {
        c.translate(x, y);
        c.scale(cfg.dir, 1);
        c.fillStyle = cfg.color;
        c.save();
        c.translate(-s * 0.42, 0);
        c.rotate(sin(t * 0.009 + ph) * 0.26 * min(m, 1));
        c.translate(s * 0.42, 0);
        c.fill(p.tail);
        c.restore();
        c.fill(p.body);
        circle(s * 0.28, -s * 0.05, 1.6, '#0b1a22');
      });
    }

    // Dolphins in the sunlit blue: close enough to glide past the home now and then.
    function dolphin(cfg, j) {
      var op = band(d, cfg.appear, [0, 0.95, 0.95, 0]);
      if (op <= 0) return;
      var s = cfg.size, x = crossX(cfg, 4, 2, s, j);
      // Porpoising: a long swimming undulation, the nose pitching along it, the tail beating in time.
      var swim = t * 0.0016 + cfg.phase + j * 1.7;
      var y = H * (cfg.y + VARY_Y[j]) + rise(cfg) + sin(swim) * 16;
      drawRig('dolphin', x, y, s / 38, cfg.dir, op, 0.2, swim * 1.8 / PI, -cos(swim) * 0.12);
    }

    // A sea turtle rowing through the sunlit zone.
    function turtleLayer(j) {
      var cfg = turtle, op = band(d, cfg.appear, [0, 0.95, 0.95, 0]);
      if (op <= 0) return;
      var s = cfg.size, x = crossX(cfg, 5, 2, s, j);
      var y = H * (cfg.y + VARY_Y[j]) + rise(cfg) + sin(t * 0.0011 + cfg.phase + j * 1.7) * 10;
      drawRig('turtle', x, y, s / 35, cfg.dir, op, 0.1, t / 1000 + j * 0.9);
    }

    // A shoal of tiny fish moving as one shimmering cluster.
    function shoal(cfg, j) {
      var op = band(d, cfg.appear, [0, 0.85, 0.85, 0]);
      if (op <= 0) return;
      var s = cfg.size, span = W + 200, prog = (t * cfg.speed + cfg.phase + span * j / n) % span;
      var x = cfg.dir > 0 ? prog - 90 : W - prog + 90;
      group(op, x, H * (cfg.y + VARY_Y[j]) + rise(cfg), cfg.dir);
      c.beginPath();
      for (var k = 0; k < shoalOffsets.length; k++) {
        var cx = shoalOffsets[k][0], cy = shoalOffsets[k][1] + sin(t * 0.004 + k + j) * 3;
        oval(cx - s * 0.55, cy - s * 0.32, s * 1.1, s * 0.64);
        c.moveTo(cx - s * 0.45, cy); c.lineTo(cx - s * 1.05, cy - s * 0.5); c.lineTo(cx - s * 1.05, cy + s * 0.5); c.closePath();
      }
      c.fillStyle = cfg.color; c.fill();
      c.restore();
    }

    // A bait ball: a ring of tiny fish swirling as one silver vortex.
    function baitBallLayer(j) {
      var cfg = baitBall, ph = cfg.phase + j * 1.7;
      var op = band(d, cfg.appear, [0, 0.9, 0.9, 0]) * (0.72 + 0.28 * sin(t * 0.0014 + ph));
      if (op <= 0) return;
      var N = 16, r = 62, s = cfg.size;
      var x = stripX(cfg.x, j) + sin(t * 0.0003 + ph) * W / n * 0.16;
      var y = H * (cfg.y + VARY_Y[j]) + rise(cfg) + sin(t * 0.0005 + ph) * 18;
      group(op, x, y);
      c.beginPath();
      for (var k = 0; k < N; k++) {
        var a = t * cfg.speed + k / N * PI * 2 + sin(t * 0.0009 + k * 2.1) * 0.18;
        var rx = r * (1 + sin(t * 0.0007 + k) * 0.14), ry = r * 0.58 * (1 + cos(t * 0.0008 + k * 1.7) * 0.14);
        var cx = cos(a) * rx, cy = sin(a) * ry, tx = -sin(a) * rx, ty = cos(a) * ry; // along the orbit
        var len = Math.sqrt(tx * tx + ty * ty) || 1, dx = tx / len * s, dy = ty / len * s, px = -dy * 0.38, py = dx * 0.38;
        c.moveTo(cx + dx, cy + dy); c.lineTo(cx + px, cy + py); c.lineTo(cx - dx * 1.1, cy - dy * 1.1); c.lineTo(cx - px, cy - py); c.closePath();
      }
      c.fillStyle = 'rgba(196,226,238,0.9)'; c.fill();
      c.restore();
    }

    // Jellyfish drift and pulse in the twilight and midnight zones.
    function jelly(cfg, i, j) {
      var op = band(d, cfg.appear, [0, 0.9, 0.9, 0]);
      if (op <= 0) return;
      var s = cfg.size, k = s / 34, ph = cfg.phase + j * 1.7, clock = t / 1000 + ph;
      // The push: after the bell squeezes it rises, then sinks back (2.8 s, with the bell).
      var u = clock / 2.8 - floor(clock / 2.8);
      var lift = (u < 0.3 ? 2 * ease(u / 0.3) : u < 0.65 ? 2 - 12 * ease((u - 0.3) / 0.35) : -10 + 10 * ease((u - 0.65) / 0.35)) * k * min(m, 1);
      var x = stripX(cfg.x, j) + sin(t * cfg.drift + ph) * 22;
      var y = H * (0.5 + VARY_Y[j]) + rise(cfg) + sin(t * 0.0012 + ph) * 14 + lift;
      group(op * 0.7); drawSprite(sprites.jelly[i], x, y - s * 0.15); c.restore();
      drawRig(i === 1 ? 'moonjelly' : 'jellyfish', x, y, k, -1, op, i === 0 ? 0.1 : 0.3, clock);
    }

    // A cuttlefish hovering through the twilight: its fin skirt ripples, its arms sway.
    function squidLayer(j) {
      var cfg = squid, op = band(d, cfg.appear, [0, 0.9, 0.9, 0]);
      if (op <= 0) return;
      var s = cfg.size, x = crossX(cfg, 3, 2, s, j);
      var y = H * (cfg.y + VARY_Y[j]) + rise(cfg) + sin(t * 0.0013 + cfg.phase + j * 1.7) * 9;
      drawRig('cuttlefish', x, y, s / 29, cfg.dir, op, 0.5, t / 1000 + j * 0.45);
    }

    // Comb jellies: glassy bells with rows of running rainbow lights.
    function combJelly(cfg, i, j) {
      var op = band(d, cfg.appear, [0, 0.9, 0.9, 0]);
      if (op <= 0) return;
      var s = cfg.size, ph = cfg.phase + j * 1.7;
      var x = stripX(cfg.x, j) + sin(t * cfg.drift + ph) * 26;
      var y = H * (cfg.y + VARY_Y[j]) + rise(cfg) + sin(t * 0.0009 + ph) * 12;
      group(op, x, y, 1, 1, sin(t * 0.0005 + ph) * 0.16);
      drawSprite(sprites.comb[i], 0, 0);
      c.beginPath(); oval(-s * 0.5, -s * 0.62, s, s * 1.24);
      strokeNow('rgba(196,230,242,0.45)', 1.2);
      // Bead j on row r belongs to color (j + r) % 3; every bead slides toward the tail.
      var a = s * 0.5, b = s * 0.62;
      for (var ci = 0; ci < 3; ci++) {
        c.beginPath();
        for (var r = 0; r < combRows.length; r++) for (var q = 0; q < 6; q++) if ((q + r) % 3 === ci) {
          var tt = (((q / 6 + t * 0.00035 + r * 0.17 + ph) % 1) + 1) % 1;
          var by = -b + tt * b * 2, bulge = Math.sqrt(max(0, 1 - (by / b) * (by / b)));
          oval(combRows[r] * a * bulge - 1.6, by - 1.6, 3.2, 3.2);
        }
        c.fillStyle = combColors[ci]; c.fill();
      }
      c.restore();
    }

    function bubbleLayer() {
      var op = band(d, [0.42, 0.55, 1], [0, 0.55, 0.55]);
      if (op <= 0) return;
      group(op);
      c.beginPath();
      for (var j = 0; j < n; j++) for (var i = 0; i < bubbles.length; i++) {
        var b = bubbles[i], ph = b[4] + j * 333;
        // The depth term makes bubbles rush up as you dive, wrapping in from below.
        var y = H + 30 - (t * b[2] + ph + d * H * SEA_PARALLAX * m) % (H + 60);
        var x = stripX(b[0], j) + sin(t * 0.003 + ph) * b[3];
        c.moveTo(x + b[1], y); c.arc(x, y, b[1], 0, 2 * PI);
      }
      strokeNow('rgba(255,255,255,0.6)', 1.2);
      c.restore();
    }

    // Bioluminescent plankton twinkling in the deep.
    function glowLayer() {
      var dband = band(d, [0.55, 0.68, 0.95, 1], [0, 1, 1, 0.3]);
      if (dband <= 0) return;
      var r0 = (0.8 - d) * H * 4.5 * m;
      c.fillStyle = '#8ffce0';
      for (var j = 0; j < n; j++) for (var i = 0; i < glow.length; i++) {
        var g = glow[i], ph = g[3] + j * 1.7;
        c.globalAlpha = dband * (0.35 + 0.65 * (0.5 + 0.5 * sin(t * g[4] + ph)));
        c.beginPath(); c.arc(stripX(g[0], j) + sin(t * 0.0006 + ph) * 10, H * ((g[1] + j * 0.37) % 1) + r0, g[2], 0, 2 * PI); c.fill();
      }
      c.globalAlpha = 1;
    }

    // Lanternfish: small dark bodies stitched with glowing photophores.
    function lanternLayer(j) {
      var cfg = lanterns, op = band(d, cfg.appear, [0, 0.9, 0.9, 0]);
      if (op <= 0) return;
      var s = cfg.size, span = W + 220, prog = (t * cfg.speed + cfg.phase + span * j / n) % span;
      var x = cfg.dir > 0 ? prog - 100 : W - prog + 100;
      group(op, x, H * (cfg.y + VARY_Y[j]) + rise(cfg), cfg.dir);
      var k, cx, cy;
      c.beginPath();
      for (k = 0; k < lanternOffsets.length; k++) {
        cx = lanternOffsets[k][0]; cy = lanternOffsets[k][1] + sin(t * 0.004 + k * 1.3 + j) * 2.5;
        oval(cx - s * 0.55, cy - s * 0.3, s * 1.1, s * 0.6);
        c.moveTo(cx - s * 0.45, cy); c.lineTo(cx - s, cy - s * 0.45); c.lineTo(cx - s, cy + s * 0.45); c.closePath();
      }
      c.fillStyle = 'rgba(28,50,68,0.95)'; c.fill();
      c.beginPath();
      for (k = 0; k < lanternOffsets.length; k++) {
        cx = lanternOffsets[k][0]; cy = lanternOffsets[k][1] + sin(t * 0.004 + k * 1.3 + j) * 2.5;
        oval(cx - s * 0.25 - 1.1, cy + s * 0.16 - 1.1, 2.2, 2.2);
        oval(cx + s * 0.2 - 1.1, cy + s * 0.18 - 1.1, 2.2, 2.2);
      }
      c.fillStyle = 'rgba(143,252,224,0.95)'; c.fill();
      c.restore();
    }

    // A siphonophore: a drifting chain of linked glowing bells.
    function siphonophoreLayer(j) {
      var cfg = siphonophore, op = band(d, cfg.appear, [0, 0.75, 0.75, 0]);
      if (op <= 0) return;
      var ph = cfg.phase + j * 1.7;
      var x = stripX(cfg.x, j) + sin(t * cfg.drift + ph) * 20;
      var y = H * (0.35 + VARY_Y[j]) + rise(cfg, 5) + sin(t * 0.0009 + ph) * 10;
      group(op, x, y);
      var pts = [], i;
      for (i = 0; i <= 10; i++) pts.push([sin(i * 0.8 + t * 0.0012 + ph) * 9, i / 10 * cfg.size]);
      c.beginPath();
      for (i = 0; i <= 10; i++) if (i === 0) c.moveTo(pts[i][0], pts[i][1]); else c.lineTo(pts[i][0], pts[i][1]);
      strokeNow('rgba(150,220,255,0.4)', 1.5);
      c.beginPath();
      for (i = 0; i <= 10; i++) { var r = i % 2 === 0 ? 2.4 : 1.4; oval(pts[i][0] - r, pts[i][1] - r, r * 2, r * 2); }
      c.fillStyle = 'rgba(174,242,255,0.85)'; c.fill();
      c.restore();
    }

    // The anglerfish: the darkest stretch of the dive gets its lantern.
    function anglerLayer() {
      var cfg = angler, op = band(d, cfg.appear, [0, 0.95, 0.95, 0]);
      if (op <= 0) return;
      var s = cfg.size, gesture = min(m, 1);
      var x = crossX(cfg, 6, 2, s, 0);
      var y = H * cfg.y + rise(cfg, 3.5) + sin(t * 0.0009 + cfg.phase) * 9;
      group(op, x, y, cfg.dir);
      // The tail fin is its own part, overlapping the joint: it swings 12° each way in 1.4 s.
      c.save();
      c.translate(-s * 0.6, s * 0.02); c.rotate(-cos(PI * t / 1400) * 0.21 * gesture); c.translate(s * 0.6, -s * 0.02);
      c.fillStyle = '#0d1e2c'; c.fill(anglerTail);
      c.restore();
      c.fillStyle = '#0d1e2c'; c.fill(anglerBody);
      c.fillStyle = '#cfe8f0'; c.fill(anglerTeeth);
      circle(s * 0.2, -s * 0.14, 2.6, '#9fd2e2');
      // The rod and its lure sway 7° each way around the rod's base, 3.2 s.
      c.save();
      c.translate(s * 0.14, -s * 0.32); c.rotate(-cos(PI * t / 3200 + cfg.phase) * 0.122 * gesture); c.translate(-s * 0.14, s * 0.32);
      c.strokeStyle = 'rgba(174,242,255,0.65)'; c.lineWidth = 2; c.lineCap = 'round'; c.stroke(anglerRod);
      group(0.65 + 0.35 * sin(t * 0.003 + cfg.phase), anglerLx, anglerLy);
      drawSprite(sprites.lure, 0, 0);
      circle(0, 0, 3.2, '#eefcff');
      c.restore();
      c.restore();
      c.restore();
    }

    // Marine snow: pale specks sinking through the deep, rushing up as you descend.
    function marineSnow() {
      var op = band(d, [0.48, 0.6, 0.96, 1], [0, 0.45, 0.45, 0.2]);
      if (op <= 0) return;
      var total = H + 40;
      group(op);
      c.beginPath();
      for (var j = 0; j < n; j++) for (var i = 0; i < snow.length; i++) {
        var s = snow[i], ph = s[3] + j * 61;
        var y = (t * s[2] + ph - d * H * 5 * m) % total;
        if (y < 0) y += total;
        y -= 20;
        var x = stripX(s[0], j) + sin(t * 0.0006 + ph) * s[4];
        c.moveTo(x + s[1], y); c.arc(x, y, s[1], 0, 2 * PI);
      }
      c.fillStyle = 'rgba(224,240,248,0.7)'; c.fill();
      c.restore();
    }

    // MARK: The frame

    function draw(nowMs, state) {
      if (!sprites) return;
      t = nowMs;
      tSwell = state.swellT != null ? state.swellT : nowMs; // the page's foam rides the front swell on this clock
      d = state.depth;
      m = state.motion == null ? 1 : state.motion;
      wy = state.waterY / S;
      water = gradTop.at(max(d, 0.4)); // the water's own colour: creatures are mixed toward it, so they sit in the sea
      // The sky as the app shows it with its surface at this waterline: the depth whose surface would sit here.
      ds = band(wy, [-300, H * 0.95], [0.28, 0.08]);

      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.globalAlpha = 1;
      ctx.clearRect(0, 0, canvas.width, canvas.height);
      ctx.setTransform(P, 0, 0, P, 0, 0);
      c = ctx;
      var i, j;

      if (wy > 0) {
        ctx.save();
        ctx.beginPath(); ctx.rect(0, 0, W, wy); ctx.clip();
        dressing();
        for (j = 0; j < n; j++) for (i = 0; i < clouds.length; i++) cloudLayer(clouds[i], j);
        // the page can keep a box clear (its headline): thin streaks and birds never cross text
        var clr = state.clear;
        if (clr) { ctx.beginPath(); ctx.rect(0, 0, W, wy); ctx.rect(clr.x, clr.y, clr.w, clr.h); ctx.clip('evenodd'); }
        for (j = 0; j < n; j++) {
          for (i = 0; i < birds.length; i++) bird(birds[i], j);
          for (i = 0; i < winds.length; i++) windLayer(winds[i], j);
        }
        ctx.restore();
      }
      surfaceLayer();
      if (wy >= H) return;
      ctx.save();
      if (wy > 0) { ctx.beginPath(); ctx.rect(0, wy, W, H - wy); ctx.clip(); }
      godRays();
      whaleLayer();
      mantaLayer();
      for (i = 0; i < fish.length; i++) for (j = 0; j < n; j++) fishLayer(fish[i], i, j);
      for (i = 0; i < dolphins.length; i++) for (j = 0; j < n; j++) dolphin(dolphins[i], j);
      for (j = 0; j < n; j++) turtleLayer(j);
      for (i = 0; i < shoals.length; i++) for (j = 0; j < n; j++) shoal(shoals[i], j);
      for (j = 0; j < n; j++) baitBallLayer(j);
      for (i = 0; i < jellies.length; i++) for (j = 0; j < n; j++) jelly(jellies[i], i, j);
      for (j = 0; j < n; j++) squidLayer(j);
      for (i = 0; i < combJellies.length; i++) for (j = 0; j < n; j++) combJelly(combJellies[i], i, j);
      bubbleLayer();
      glowLayer();
      for (j = 0; j < n; j++) lanternLayer(j);
      for (j = 0; j < n; j++) siphonophoreLayer(j);
      anglerLayer();
      marineSnow();
      ctx.restore();
    }

    return { resize: resize, draw: draw };
  }

  window.SurfSea = { create: create };
})();
