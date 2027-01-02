// An app on a home screen has no reload button. Coming back to it after a while shows what's new,
// but never at the cost of something half written, a photo being looked at, or your place far down.
export const freshen = ({ away, scrolled, busy, fields }) =>
  away >= 5 * 60000 && scrolled < 400 && !busy && fields.every((f) => (f.type === "checkbox" ? f.checked === f.defaultChecked : f.value === (f.defaultValue ?? "")));
