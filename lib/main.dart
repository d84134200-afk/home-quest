import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  final auth = FirebaseAuth.instance;
  if (auth.currentUser == null) {
    await auth.signInAnonymously();
  }
  runApp(const HomeQuestApp());
}

class HomeQuestApp extends StatelessWidget {
  const HomeQuestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Home Quest',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7657E8)),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final db = FirebaseFirestore.instance;
  final functions = FirebaseFunctions.instance;
  final nameController = TextEditingController();
  final codeController = TextEditingController();
  final taskController = TextEditingController();
  bool busy = false;

  String get uid => FirebaseAuth.instance.currentUser!.uid;

  DocumentReference<Map<String, dynamic>> get myUser =>
      db.collection('users').doc(uid);

  Future<void> runBusy(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
    } on FirebaseFunctionsException catch (e) {
      showMessage(e.message ?? 'Ошибка. Попробуйте ещё раз.');
    } catch (e) {
      showMessage('Не получилось выполнить действие: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> createFamily() async {
    await runBusy(() async {
      final result = await functions.httpsCallable('createFamily').call({
        'familyName': nameController.text.trim().isEmpty
            ? 'Моя семья'
            : nameController.text.trim(),
      });
      showMessage('Семья создана! Код: ${result.data['code']}');
    });
  }

  Future<void> joinFamily() async {
    await runBusy(() async {
      await functions.httpsCallable('joinFamily').call({
        'code': codeController.text.trim(),
      });
      showMessage('Вы присоединились к семье!');
    });
  }

  Future<void> addTask(String familyId) async {
    final title = taskController.text.trim();
    if (title.isEmpty) return;
    await runBusy(() async {
      await db.collection('families').doc(familyId).collection('tasks').add({
        'title': title,
        'points': 10,
        'status': 'open',
        'createdAt': FieldValue.serverTimestamp(),
      });
      taskController.clear();
    });
  }

  Future<void> completeTask(String familyId, String taskId) async {
    await runBusy(() async {
      await db.collection('families').doc(familyId)
          .collection('tasks').doc(taskId).update({'status': 'completed'});
    });
  }

  Future<void> approveTask(String familyId, String taskId) async {
    await runBusy(() async {
      await functions.httpsCallable('approveTask').call({
        'familyId': familyId,
        'taskId': taskId,
      });
      showMessage('Задание подтверждено! Начислено 10 очков.');
    });
  }

  @override
  void dispose() {
    nameController.dispose();
    codeController.dispose();
    taskController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: myUser.snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data!.data();
        final familyId = user?['familyId'] as String?;
        if (familyId == null) return setupScreen();

        final role = user?['role'] ?? 'child';
        return familyScreen(familyId, role, user?['points'] ?? 0);
      },
    );
  }

  Widget setupScreen() {
    return Scaffold(
      appBar: AppBar(title: const Text('Home Quest 🏡')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Домашние дела превращаются в игру!',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          const Text('Для родителя'),
          TextField(
            controller: nameController,
            decoration: const InputDecoration(
              labelText: 'Название семьи',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: busy ? null : createFamily,
            child: const Text('Создать семью'),
          ),
          const Divider(height: 40),
          const Text('Для ребёнка'),
          TextField(
            controller: codeController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(
              labelText: 'Код семьи из 6 цифр',
              border: OutlineInputBorder(),
            ),
          ),
          FilledButton.tonal(
            onPressed: busy ? null : joinFamily,
            child: const Text('Присоединиться'),
          ),
          if (busy) const LinearProgressIndicator(),
        ],
      ),
    );
  }

  Widget familyScreen(String familyId, String role, int points) {
    final isParent = role == 'parent';
    final familyRef = db.collection('families').doc(familyId);
    final tasksRef = familyRef.collection('tasks');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home Quest 🏡'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text('⭐ $points',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (isParent)
            StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: familyRef.snapshots(),
              builder: (context, snap) {
                final code = snap.data?.data()?['joinCode'] ?? '...';
                return Card(
                  margin: const EdgeInsets.all(12),
                  child: ListTile(
                    leading: const Icon(Icons.family_restroom),
                    title: const Text('Код для ребёнка'),
                    subtitle: Text('$code',
                        style: const TextStyle(
                            fontSize: 24, fontWeight: FontWeight.bold)),
                  ),
                );
              },
            ),
          if (isParent)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: taskController,
                      decoration: const InputDecoration(
                        hintText: 'Например: убрать комнату',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: busy ? null : () => addTask(familyId),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: tasksRef.orderBy('createdAt', descending: true).snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return const Center(child: Text('Ошибка загрузки заданий'));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const Center(
                    child: Text('Пока нет заданий. Добавьте первое!'),
                  );
                }
                return ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data();
                    final status = data['status'] ?? 'open';
                    final title = data['title'] ?? 'Задание';
                    final pointsForTask = data['points'] ?? 10;
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      child: ListTile(
                        leading: Icon(
                          status == 'approved'
                              ? Icons.check_circle
                              : status == 'completed'
                                  ? Icons.hourglass_top
                                  : Icons.task_alt,
                          color: status == 'approved' ? Colors.green : null,
                        ),
                        title: Text(title),
                        subtitle: Text(
                          status == 'approved'
                              ? 'Выполнено • +$pointsForTask ⭐'
                              : status == 'completed'
                                  ? 'Ждёт подтверждения'
                                  : 'Награда: $pointsForTask ⭐',
                        ),
                        trailing: status == 'open' && !isParent
                            ? FilledButton(
                                onPressed: busy
                                    ? null
                                    : () => completeTask(familyId, doc.id),
                                child: const Text('Готово'),
                              )
                            : status == 'completed' && isParent
                                ? FilledButton.tonal(
                                    onPressed: busy
                                        ? null
                                        : () => approveTask(familyId, doc.id),
                                    child: const Text('Подтвердить'),
                                  )
                                : null,
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (busy) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}
