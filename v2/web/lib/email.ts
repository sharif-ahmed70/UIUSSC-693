// Email clean-up and typo hints for the login form.
// The real student check is private.is_student_email() in the database; this only helps people
// notice a mistyped address before a code is sent to a mailbox that does not exist.

// Program subdomains of uiu.ac.bd (keep in step with migration 20261127000005).
export const UIU_PROGRAMS = [
  'bscse', 'bba', 'bba-ais', 'bseee', 'bsce', 'bsds', 'bsbge', 'bpharm', 'bseco', 'bsseds', 'baeng',
] as const

// Spaces can never be part of an address, so "x@bba. uiu.ac.bd" becomes "x@bba.uiu.ac.bd".
export const cleanEmail = (raw: string) => raw.normalize('NFKC').replace(/\s+/g, '').toLowerCase()

const GMAIL_TYPOS = /^(gnail|gmial|gmai|gmsil|gamil|gmaill|gmailm|gmal|gmil)\.(com|co|cm)$|^gmail\.(co|cm|con|om|comm)$/

// Returns a corrected address when the domain looks like a known slip, otherwise null.
export function suggestEmail(email: string): string | null {
  const at = email.lastIndexOf('@')
  if (at < 1 || email.indexOf('@') !== at) return null
  const local = email.slice(0, at)
  const domain = email.slice(at + 1)

  if (GMAIL_TYPOS.test(domain)) return `${local}@gmail.com`

  if (domain === 'uiu.ac.bd' || UIU_PROGRAMS.some((p) => domain === `${p}.uiu.ac.bd`)) return null

  // Find the program code wherever it appears: "bscse.uiu.edu.bd", "uiu.bscse.ac.bd", "bba.ac.bd", …
  const parts = domain.split('.').filter(Boolean)
  const program = UIU_PROGRAMS.find((p) => parts.includes(p))
    ?? (parts.includes('bcse') ? 'bscse' : undefined)
  return program ? `${local}@${program}.uiu.ac.bd` : null
}
