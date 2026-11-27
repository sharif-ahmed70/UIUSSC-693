import type { Outcome } from './types'

const bnDigits = '০১২৩৪৫৬৭৮৯'
export const bn = (n: number | string) => String(n).replace(/[0-9]/g, (d) => bnDigits[Number(d)])

export const componentBn: Record<string, string> = {
  whole_blood: 'হোল ব্লাড',
  packed_red_cells: 'RBC (প্যাকড রেড সেল)',
  platelets: 'প্লাটিলেট',
  plasma: 'প্লাজমা',
}

export const requestStatusBn: Record<string, string> = {
  open: 'খোলা',
  fulfilled: 'রক্ত পাওয়া গেছে',
  closed_elsewhere: 'অন্য জায়গা থেকে ব্যবস্থা হয়েছে',
  cancelled: 'বন্ধ',
  expired: 'মেয়াদ শেষ',
}

export const outcomeBn: Record<Outcome, string> = {
  no_answer: 'ফোন ধরেননি',
  call_back: 'পরে কল করতে বলেছেন',
  not_today: 'আজ পারবেন না',
  wrong_area: 'এই এলাকায় আসতে পারবেন না',
  recently_donated: 'সম্প্রতি রক্ত দিয়েছেন',
  wrong_number: 'ভুল নম্বর',
  do_not_call: 'আর কল চান না',
  agreed: 'দিতে রাজি হয়েছেন',
  donated: 'রক্ত দেওয়া সম্পন্ন',
}

export const outcomeOrder: Outcome[] = [
  'no_answer', 'call_back', 'not_today', 'wrong_area',
  'recently_donated', 'wrong_number', 'do_not_call', 'agreed',
]

export const finalOutcomes: Outcome[] = ['not_today', 'wrong_area', 'recently_donated', 'wrong_number', 'do_not_call', 'donated']

// Reasons a new number cannot be opened, as the student should read them.
export const blockBn: Record<string, string> = {
  outcome_pending: 'আগের নম্বরে কী হলো, সেটা জানালে পরের নম্বর খুলবে।',
  daily_limit: '২৪ ঘণ্টায় যতগুলো নম্বর খোলা যায়, সব খোলা হয়ে গেছে। ব্লাড টিমের সাহায্য চান।',
  monthly_limit: '৩০ দিনের সীমা পূর্ণ হয়েছে। ব্লাড টিমের সাহায্য চান।',
  not_needed: 'প্রয়োজনীয় সংখ্যক ডোনার রাজি হয়েছেন।',
  no_available_donor: 'এই মুহূর্তে আর কোনো উপযুক্ত ডোনার খালি নেই। কাছাকাছি এলাকা যোগ করুন বা সাহায্য চান।',
  request_closed: 'এই রিকোয়েস্ট বন্ধ হয়ে গেছে।',
}

export const revealStatusBn: Record<string, string> = {
  busy: 'এই ডোনার এখন অন্য একজনের সঙ্গে কথা বলছেন। অন্য কার্ড থেকে চেষ্টা করুন।',
  unavailable: 'এই ডোনারকে এখন আর দেখানো যাচ্ছে না। তালিকা হালনাগাদ হয়েছে।',
  retry_later: 'একই ডোনারকে আবার কল করতে আরেকটু অপেক্ষা করুন।',
  ...blockBn,
}

// Database error codes shown as instructions.
export const errorBn: Record<string, string> = {
  AUTH_REQUIRED: 'আবার লগইন করুন।',
  SERVICE_CLOSED: 'অনলাইনে নিজে ডোনার খোঁজার সেবা এখন বন্ধ। ব্লাড টিমকে সরাসরি জানান।',
  NOT_VERIFIED: 'আগে একবার UIU শিক্ষার্থী হিসেবে যাচাই করুন।',
  UIU_STUDENT_EMAIL_REQUIRED: 'UIU শিক্ষার্থীর ইমেইল দিয়ে লগইন করলে তবেই যাচাই হয়। অন্য উপায়ে যাচাই করতে ব্লাড টিমের সঙ্গে যোগাযোগ করুন।',
  INVALID_PHONE: 'ফোন নম্বরটি ঠিক নেই। ০১ দিয়ে শুরু ১১ অঙ্কের নম্বর দিন।',
  STUDENT_ID_IN_USE: 'এই স্টুডেন্ট আইডি দিয়ে আরেকটি অ্যাকাউন্ট যাচাই করা আছে। ব্লাড টিম বিষয়টি দেখবে।',
  TRIMESTER_NOT_CONFIGURED: 'এই ট্রাইমেস্টারের তারিখ এখনও ঠিক করা হয়নি। ব্লাড টিমকে জানান।',
  ONE_OPEN_REQUEST: 'আপনার একটি রিকোয়েস্ট খোলা আছে। নতুনটি দেওয়ার আগে সেটি শেষ বা বন্ধ করুন।',
  INVALID_HOSPITAL: 'তালিকা থেকে একটি হাসপাতাল বেছে নিন।',
  INVALID_NEEDED_AT: 'কখন লাগবে, সেটা আগামী ১৪ দিনের মধ্যে একটি সময় দিন।',
  TOO_SOON: 'আগে কল করুন। নম্বর খোলার এক মিনিট পর "ফোন ধরেননি" জানানো যায়।',
  OUTCOME_FINAL: 'এই ডোনারের ফলাফল আগেই জানানো হয়েছে।',
  REQUEST_CLOSED: 'এই রিকোয়েস্ট বন্ধ হয়ে গেছে।',
  REQUEST_NOT_FOUND: 'রিকোয়েস্টটি পাওয়া যায়নি।',
  CARD_NOT_FOUND: 'কার্ডটি পাওয়া যায়নি। পাতাটি আবার খুলুন।',
  NOT_A_NEARBY_AREA: 'এই এলাকাটি হাসপাতালের কাছাকাছি তালিকায় নেই।',
  NOT_AUTHORIZED: 'এই পাতাটি শুধু ব্লাড কো-অর্ডিনেটরের জন্য।',
  INVALID_GRANT: 'একবারে ১ থেকে ৩টি অতিরিক্ত নম্বর দেওয়া যায়।',
  REASON_REQUIRED: 'কারণ লিখুন (অন্তত ৫ অক্ষর)।',
  INVALID_LINK: 'লিংকটির মেয়াদ শেষ হয়ে গেছে বা লিংকটি ভুল। ক্লাবের কাছে নতুন লিংক চান।',
  DUPLICATE_PHONE: 'এই নম্বরটি আরেকজন ডোনারের নামে আছে।',
  AREAS_REQUIRED: 'আগে অন্তত একটি এলাকা বেছে নিন।',
  INVALID_DATE: 'শেষ রক্তদানের তারিখ ভবিষ্যতের হতে পারে না।',
}

export const errorText = (code: string) => errorBn[code] ?? 'কিছু একটা ঠিকমতো হয়নি। আবার চেষ্টা করুন।'

// "দুপুর ১:২৬" style times in Dhaka, the way people say them.
export const timeBn = (iso: string | null) => {
  if (!iso) return ''
  const parts = new Intl.DateTimeFormat('en-GB', {
    hour: 'numeric', minute: '2-digit', hourCycle: 'h23', timeZone: 'Asia/Dhaka',
  }).formatToParts(new Date(iso))
  const h = Number(parts.find((p) => p.type === 'hour')?.value ?? 0)
  const m = parts.find((p) => p.type === 'minute')?.value ?? '00'
  const period = h < 4 ? 'রাত' : h < 6 ? 'ভোর' : h < 12 ? 'সকাল' : h < 15 ? 'দুপুর' : h < 18 ? 'বিকেল' : h < 20 ? 'সন্ধ্যা' : 'রাত'
  return `${period} ${bn(h % 12 === 0 ? 12 : h % 12)}:${bn(m)}`
}

export const dateTimeBn = (iso: string) => {
  const date = new Intl.DateTimeFormat('bn-BD', {
    weekday: 'long', day: 'numeric', month: 'long', timeZone: 'Asia/Dhaka',
  }).format(new Date(iso))
  return `${date}, ${timeBn(iso)}`
}

// +8801712345678 → 01712 345678 (Latin digits so it can be dialled or copied)
export const phoneLocal = (e164: string) => {
  const local = e164.replace(/^\+88/, '')
  return `${local.slice(0, 5)} ${local.slice(5)}`
}
