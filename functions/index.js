const { onCall, HttpsError } = require('firebase-functions/v2/https');
const admin = require('firebase-admin');
const crypto = require('crypto');
admin.initializeApp();
const db = admin.firestore();

function requireUser(request) {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Нужно войти в аккаунт.');
  return request.auth.uid;
}
function makeCode() {
  return String(crypto.randomInt(100000, 999999));
}

exports.createFamily = onCall(async (request) => {
  const uid = requireUser(request);
  const familyName = String(request.data.familyName || 'Моя семья').slice(0, 60);
  const code = makeCode();
  const familyRef = db.collection('families').doc();
  await db.runTransaction(async (tx) => {
    tx.set(familyRef, { name: familyName, joinCode: code, parentUid: uid, createdAt: admin.firestore.FieldValue.serverTimestamp() });
    tx.set(db.collection('users').doc(uid), {
      familyId: familyRef.id, role: 'parent', displayName: 'Родитель', points: 0
    }, { merge: true });
  });
  return { familyId: familyRef.id, code };
});

exports.joinFamily = onCall(async (request) => {
  const uid = requireUser(request);
  const code = String(request.data.code || '').trim();
  if (!/^\d{6}$/.test(code)) throw new HttpsError('invalid-argument', 'Введите шестизначный код.');
  const matches = await db.collection('families').where('joinCode', '==', code).limit(2).get();
  if (matches.empty) throw new HttpsError('not-found', 'Семья с таким кодом не найдена.');
  if (matches.size > 1) throw new HttpsError('already-exists', 'Код неоднозначен. Попросите родителя создать новый.');
  const family = matches.docs[0];
  await db.runTransaction(async (tx) => {
    tx.set(db.collection('users').doc(uid), {
      familyId: family.id, role: 'child', displayName: 'Ребёнок', points: 0
    }, { merge: true });
    tx.update(family.ref, { childUid: uid });
  });
  return { familyId: family.id };
});

exports.approveTask = onCall(async (request) => {
  const uid = requireUser(request);
  const familyId = String(request.data.familyId || '');
  const taskId = String(request.data.taskId || '');
  const userSnap = await db.collection('users').doc(uid).get();
  if (!userSnap.exists || userSnap.data().familyId !== familyId || userSnap.data().role !== 'parent') {
    throw new HttpsError('permission-denied', 'Подтвердить задание может только родитель этой семьи.');
  }
  const familyRef = db.collection('families').doc(familyId);
  const taskRef = familyRef.collection('tasks').doc(taskId);
  await db.runTransaction(async (tx) => {
    const [familySnap, taskSnap] = await Promise.all([tx.get(familyRef), tx.get(taskRef)]);
    if (!familySnap.exists || !taskSnap.exists || taskSnap.data().status !== 'completed') {
      throw new HttpsError('failed-precondition', 'Задание ещё не выполнено или не найдено.');
    }
    const childUid = familySnap.data().childUid;
    if (!childUid) throw new HttpsError('failed-precondition', 'Ребёнок ещё не подключён.');
    tx.update(taskRef, { status: 'approved' });
    tx.set(db.collection('users').doc(childUid), {
      points: admin.firestore.FieldValue.increment(Number(taskSnap.data().points || 10))
    }, { merge: true });
  });
  return { ok: true };
});
