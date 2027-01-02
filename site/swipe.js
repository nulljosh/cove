// A finger moved across a photo: 1 is the next one, -1 the one before, 0 is not a swipe.
export const swipe = (dx, dy) => (Math.abs(dx) < 50 || Math.abs(dx) < Math.abs(dy) * 1.5 ? 0 : dx < 0 ? 1 : -1);
