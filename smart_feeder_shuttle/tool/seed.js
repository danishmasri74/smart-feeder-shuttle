#!/usr/bin/env node
// Seeds a fresh Firebase project: the proposal's routes and the first admin.
//
//   node tool/seed.js            routes + first admin (asks for email, name, password)
//   node tool/seed.js routes     routes only
//   add --reset-routes           overwrite existing routes with the proposal values
//   node tool/seed.js drivers    3 approved demo drivers with cars (one shared password)
//
// Uses your Firebase CLI login (run `firebase login` first). The password is
// typed here, hidden, and goes straight to Firebase Authentication. It is not
// stored anywhere. Routes that already exist are left as they are.
const { execSync } = require('child_process');
const path = require('path');
const readline = require('readline');

const PROJECT = process.env.FIREBASE_PROJECT || 'feeder-shuttle';
const lib = path.join(execSync('npm root -g').toString().trim(), 'firebase-tools', 'lib');
const auth = require(path.join(lib, 'auth'));
const scopes = require(path.join(lib, 'scopes'));

const FS = `https://firestore.googleapis.com/v1/projects/${PROJECT}/databases/(default)/documents`;
const IDT = `https://identitytoolkit.googleapis.com/v1/projects/${PROJECT}`;

let cachedToken;
async function token() {
  if (cachedToken) return cachedToken;
  const acct = auth.getGlobalDefaultAccount();
  if (!acct) throw new Error('Run `firebase login` first.');
  cachedToken = (await auth.getAccessToken(acct.tokens.refresh_token, [scopes.CLOUD_PLATFORM, scopes.EMAIL, scopes.OPENID])).access_token;
  return cachedToken;
}

async function call(method, url, body, okStatuses = []) {
  const res = await fetch(url, {
    method,
    headers: { Authorization: `Bearer ${await token()}`, 'Content-Type': 'application/json', 'x-goog-user-project': PROJECT },
    body: body ? JSON.stringify(body) : undefined,
  });
  const json = await res.json().catch(() => ({}));
  if (!res.ok && !okStatuses.includes(res.status)) throw new Error(`${res.status} ${json.error?.message || JSON.stringify(json)}`);
  return { status: res.status, json };
}

function val(v) {
  if (v === null) return { nullValue: null };
  if (typeof v === 'string') return { stringValue: v };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (typeof v === 'number') return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(val) } };
  return { mapValue: { fields: fields(v) } };
}
const fields = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, val(v)]));

// Proposal §2.2: pilot route both ways (live) and the expansion route (paused).
const common = { minPassengers: 3, maxSeats: 4, cutoffMinutes: 15, qrSeconds: 60 };
const ROUTES = {
  tandok_lrt: { ...common, name: 'Jalan Tandok Hostel → Bank Rakyat–Bangsar LRT', shortLabel: 'To Bangsar LRT', origin: 'Jalan Tandok Hostel', destination: 'Bangsar LRT', pickup: 'Gate A', dropoff: 'Bank Rakyat–Bangsar LRT', departureTimes: ['07:00', '07:30', '08:00', '08:30', '12:30'], active: true, sort: 1 },
  lrt_tandok: { ...common, name: 'Bank Rakyat–Bangsar LRT → Jalan Tandok Hostel', shortLabel: 'To Tandok Hostel', origin: 'Bangsar LRT', destination: 'Jalan Tandok Hostel', pickup: 'Exit B pickup bay', dropoff: 'Gate A', departureTimes: ['09:00', '13:30', '17:30', '18:00', '19:00'], active: true, sort: 2 },
  pantai_kerinchi: { ...common, name: 'Jalan Pantai Endah Hostel → Kerinchi LRT', shortLabel: 'To Kerinchi LRT', origin: 'Jalan Pantai Endah Hostel', destination: 'Kerinchi LRT', pickup: 'Main gate', dropoff: 'Kerinchi LRT', departureTimes: ['07:30', '08:00'], active: false, sort: 3 },
  kerinchi_pantai: { ...common, name: 'Kerinchi LRT → Jalan Pantai Endah Hostel', shortLabel: 'To Pantai Endah', origin: 'Kerinchi LRT', destination: 'Jalan Pantai Endah Hostel', pickup: 'Kerinchi LRT', dropoff: 'Main gate', departureTimes: ['17:30', '18:00'], active: false, sort: 4 },
};

async function seedRoutes(overwrite) {
  for (const [id, data] of Object.entries(ROUTES)) {
    const f = fields(data);
    f.fare = { doubleValue: 6.0 };
    f.commissionPct = { doubleValue: 15.0 };
    const guard = overwrite ? '' : '?currentDocument.exists=false';
    const { status } = await call('PATCH', `${FS}/routes/${id}${guard}`, { fields: f }, [400, 409]);
    console.log(status < 300 ? `  + route ${id}${overwrite ? ' (reset)' : ''}` : `  = route ${id} already exists, left unchanged`);
  }
}

function ask(rl, q, hidden = false) {
  return new Promise((resolve) => {
    if (!hidden) return rl.question(q, resolve);
    const write = rl._writeToOutput;
    rl._writeToOutput = (s) => rl.output.write(s.includes(q) ? s : '');
    rl.question(q, (a) => {
      rl._writeToOutput = write;
      rl.output.write('\n');
      resolve(a);
    });
  });
}

async function seedAdmin() {
  const rl = readline.createInterface({ input: process.stdin, output: process.stdout, terminal: true });
  const email = (await ask(rl, 'Admin email: ')).trim().toLowerCase();
  const name = (await ask(rl, 'Admin full name: ')).trim();
  let uid;
  const found = await call('POST', `${IDT}/accounts:lookup`, { email: [email] });
  if (found.json.users?.length) {
    uid = found.json.users[0].localId;
    console.log('  = login already exists, keeping its password');
  } else {
    const password = await ask(rl, 'Password (hidden, min 8 characters): ', true);
    if (password.length < 8) throw new Error('Password must be at least 8 characters.');
    const created = await call('POST', `${IDT}/accounts`, { email, password, displayName: name, emailVerified: true });
    uid = created.json.localId;
    console.log('  + login created');
  }
  rl.close();
  const mask = ['role', 'name', 'email', 'status'].map((f) => `updateMask.fieldPaths=${f}`).join('&');
  await call('PATCH', `${FS}/users/${uid}?${mask}`, { fields: fields({ role: 'admin', name, email, status: 'active' }) });
  console.log(`  + ${email} is an admin`);
}

// Approved demo drivers with their cars. ".test" addresses can never receive mail.
const DRIVERS = [
  { key: 'ahmad', name: 'Ahmad Rizal', phone: '012-345 6701', model: 'Perodua Bezza', plate: 'VKL 4821' },
  { key: 'siti', name: 'Siti Aminah', phone: '012-345 6702', model: 'Proton Saga', plate: 'WXY 3156' },
  { key: 'raj', name: 'Rajesh Kumar', phone: '012-345 6703', model: 'Perodua Myvi', plate: 'BQP 7720' },
];

async function seedDrivers() {
  const rl = readline.createInterface({ input: process.stdin, output: process.stdout, terminal: true });
  let password;
  for (const d of DRIVERS) {
    const email = `${d.key}.driver@feeder-shuttle.test`;
    let uid;
    const found = await call('POST', `${IDT}/accounts:lookup`, { email: [email] });
    if (found.json.users?.length) {
      uid = found.json.users[0].localId;
    } else {
      if (!password) {
        password = await ask(rl, 'Password for all demo drivers (hidden, min 8 characters): ', true);
        if (password.length < 8) throw new Error('Password must be at least 8 characters.');
      }
      uid = (await call('POST', `${IDT}/accounts`, { email, password, displayName: d.name, emailVerified: true })).json.localId;
    }
    const vehicleId = `demo_${d.key}`;
    await call('PATCH', `${FS}/vehicles/${vehicleId}`, {
      fields: fields({
        ownerId: uid,
        model: d.model,
        plate: d.plate,
        capacity: 4,
        permitStatus: 'approved',
        documents: { 'Driving licence': true, 'E-hailing (EVP) permit': true, 'Vehicle insurance': true, 'Road tax & car photos': true },
      }),
    });
    await call('PATCH', `${FS}/users/${uid}`, {
      fields: fields({ role: 'driver', name: d.name, email, phone: d.phone, status: 'active', available: true, vehicleId, demo: true }),
    });
    console.log(`  + ${email} · ${d.model} ${d.plate} · approved`);
  }
  rl.close();
}

(async () => {
  console.log(`Seeding Firebase project "${PROJECT}"`);
  const step = process.argv[2];
  if (step === 'drivers') {
    console.log('Demo drivers:');
    await seedDrivers();
  } else {
    console.log('Routes:');
    await seedRoutes(process.argv.includes('--reset-routes'));
    if (step !== 'routes') {
      console.log('First admin:');
      await seedAdmin();
    }
  }
  console.log('Done.');
})().catch((e) => {
  console.error('Seeding failed:', e.message);
  process.exit(1);
});
