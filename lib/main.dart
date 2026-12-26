import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math';
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
   url: 'https://xgufyhbcwetlemgclrjq.supabase.co',
    publishableKey: 'sb_publishable_E5d0VyQOSQ27JNN3IUTlIQ_jk4wahqU',
  );

  runApp(const FixSensitivityApp());
}
const red = Color(0xFFFF2020);
const dark = Color(0xFF101010);
const panel = Color(0xFF202020);

class FixSensitivityApp extends StatelessWidget {
  const FixSensitivityApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Fix Sensitivity',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: dark,
        colorScheme: const ColorScheme.dark(primary: red),
      ),
      home: const MainPage(),
    );
  }
}

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int page = 0;
  bool loaded = false;

  double camera = 100;
  double scope = 100;
  double shooting = 100;
  double gyro = 100;

  List<Map<String, dynamic>> profiles = [];
bool licenseValid = false;
bool adminLoggedIn = false;
String? createdLicenseKey;
bool creatingLicense = false;
bool showAdminLogin = false;

final emailController = TextEditingController();
final passwordController = TextEditingController();

bool checkingLicense = false;

  String licenseMessage = '';

  final TextEditingController licenseController =
      TextEditingController();
  @override
  void initState() {
    super.initState();
    loadData();
  }

 Future<void> loadData() async {
  final prefs = await SharedPreferences.getInstance();

  List<Map<String, dynamic>> saved = [];

  try {
    final raw = prefs.getString('custom_profiles');
    if (raw != null) {
      saved = (jsonDecode(raw) as List)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
  } catch (_) {
    saved = [];
  }

  if (!mounted) return;

  setState(() {
    camera = prefs.getDouble('camera') ?? 100;
    scope = prefs.getDouble('scope') ?? 100;
    shooting = prefs.getDouble('shooting') ?? 100;
    gyro = prefs.getDouble('gyro') ?? 100;
    profiles = saved;
    loaded = true;
  });

  final savedKey = prefs.getString('license_key');

  if (savedKey != null && savedKey.isNotEmpty) {
    await activateKey(savedKey, rememberKey: false);
  }
}

 Future<void> adminLogin(
  String email,
  String password,
) async {
  try {
    final response = await Supabase.instance.client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    final userId = response.user?.id;

    if (userId == null) {
      throw Exception('Пользователь не найден');
    }

    final admin = await Supabase.instance.client
        .from('app_admins')
        .select('user_id')
        .eq('user_id', userId)
        .maybeSingle();

    if (admin == null) {
      await Supabase.instance.client.auth.signOut();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('У этого аккаунта нет прав администратора'),
        ),
      );
      return;
    }

    if (!mounted) return;

    setState(() {
      adminLoggedIn = true;
      showAdminLogin = false;
    });

  } catch (e) {
    print('ОШИБКА ВХОДА: $e');

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ошибка входа: $e'),
      ),
    );
  }
}

 Future<void> activateKey(
    String key, {
    bool rememberKey = true,
  }) async {
    if (key.trim().isEmpty) {
      setState(() {
        licenseMessage = 'Введи ключ доступа';
      });
      return;
    }

    setState(() {
      checkingLicense = true;
      licenseMessage = '';
    });

    try {
      final prefs = await SharedPreferences.getInstance();

      String? deviceId = prefs.getString('fix_device_id');

      if (deviceId == null) {
        final random = Random.secure();

        deviceId = List.generate(
          32,
          (_) => random.nextInt(16).toRadixString(16),
        ).join();

        await prefs.setString('fix_device_id', deviceId);
      }

      final response = await Supabase.instance.client.rpc(
        'activate_license',
        params: {
          'p_key': key.trim(),
          'p_device_id': deviceId,
        },
      );

      final result = Map<String, dynamic>.from(response as Map);

      if (result['success'] == true) {
        if (rememberKey) {
          await prefs.setString('license_key', key.trim());
        }

        if (!mounted) return;

        setState(() {
          licenseValid = true;
          licenseMessage = '';
        });
      } else {
        if (!mounted) return;

        setState(() {
          licenseValid = false;
          licenseMessage =
              result['message']?.toString() ?? 'Ключ не подходит';
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        licenseMessage = 'Ошибка подключения. Проверь интернет.';
      });
    } finally {
      if (mounted) {
        setState(() {
          checkingLicense = false;
        });
      }
    }
  }
 Future<void> saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('camera', camera);
    await prefs.setDouble('scope', scope);
    await prefs.setDouble('shooting', shooting);
    await prefs.setDouble('gyro', gyro);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Настройки сохранены!')),
    );
  }

  Future<void> saveProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('custom_profiles', jsonEncode(profiles));
  }

  Future<void> createProfile() async {
    final controller = TextEditingController();

    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Новый профиль'),
        content: TextField(
          controller: controller,
          maxLength: 25,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Название профиля',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
           style: ElevatedButton.styleFrom(
  backgroundColor: red,
  foregroundColor: Colors.white,
  elevation: 12,
  shadowColor: red.withOpacity(0.6),
  padding: const EdgeInsets.symmetric(
    horizontal: 28,
    vertical: 15,
  ),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
    side: BorderSide(
      color: Colors.redAccent.withOpacity(0.8),
      width: 1.2,
    ),
  ),
),
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                Navigator.pop(ctx, controller.text.trim());
              }
            },
            child: const Text('Создать'),
          ),
        ],
      ),
    );

    controller.dispose();

    if (name == null) return;

    setState(() {
      profiles.add({
        'name': name,
        'camera': camera,
        'scope': scope,
        'shooting': shooting,
        'gyro': gyro,
      });
    });

    await saveProfiles();
  }

  Future<void> selectProfile(Map<String, dynamic> profile) async {
    setState(() {
      camera = (profile['camera'] as num).toDouble();
      scope = (profile['scope'] as num).toDouble();
      shooting = (profile['shooting'] as num).toDouble();
      gyro = (profile['gyro'] as num).toDouble();
    });

    await saveSettings();
  }

  Future<void> deleteProfile(int index) async {
    setState(() => profiles.removeAt(index));
    await saveProfiles();
  }

  Future<void> resetSettings() async {
    setState(() {
      camera = 100;
      scope = 100;
      shooting = 100;
      gyro = 100;
    });
    await saveSettings();
  }

 Widget actionCard(
  String title,
  String subtitle,
  IconData icon,
  VoidCallback action,
) {
  return Card(
    color: panel,
    elevation: 8,
    shadowColor: red.withOpacity(0.35),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(
        color: red.withOpacity(0.55),
        width: 1.2,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: action,
      splashColor: red.withOpacity(0.2),
      highlightColor: red.withOpacity(0.08),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: red.withOpacity(0.15),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: red.withOpacity(0.5),
                ),
              ),
              child: Icon(
                icon,
                color: red,
                size: 30,
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withOpacity(0.65),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              color: red,
              size: 18,
            ),
          ],
        ),
      ),
    ),
  );
}
  Widget sliderCard(
    String title,
    double value,
    ValueChanged<double> change,
  ) {
    return Card(
      color: panel,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  value.round().toString(),
                  style: const TextStyle(
                    color: red,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            Slider(
              value: value,
              min: 0,
              max: 200,
              divisions: 200,
              activeColor: red,
              onChanged: change,
            ),
          ],
        ),
      ),
    );
  }

  Widget homeScreen() {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const SizedBox(height: 22),
        const Icon(
          Icons.sports_esports,
          color: red,
          size: 75,
        ),
        const SizedBox(height: 12),
        const Text(
          'FIX SENSITIVITY',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 29,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'YOUR GAME. YOUR SETTINGS.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: red,
            letterSpacing: 2,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 30),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF5C0909), Color(0xFF211010)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: red.withValues(alpha: 0.6)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'STANDOFF 2',
                style: TextStyle(
                  color: red,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 12),
              Text(
                'НАСТРОЙ СВОЮ ИГРУ',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Создавай профили и подбирай удобную чувствительность.',
                style: TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        actionCard(
          'НАСТРОЙКИ',
'Камера, прицел, стрельба и гироскоп',
          Icons.tune,
          () => setState(() => page = 1),
        ),
        actionCard(
          'МОИ ПРОФИЛИ',
          'Твои сохранённые настройки',
          Icons.person,
          () => setState(() => page = 2),
        ),
        actionCard(
          'СОЗДАТЬ ПРОФИЛЬ',
          'Сохрани свой игровой стиль',
          Icons.add_circle_outline,
          createProfile,
        ),
        const SizedBox(height: 20),
        const Center(
          child: Text(
            'FIX SENSITIVITY • VERSION 1.0',
            style: TextStyle(color: Colors.white38, fontSize: 11),
          ),
        ),
      ],
    );
  }

Widget adminLoginScreen() {
  return Scaffold(
    backgroundColor: dark,
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.admin_panel_settings,
              color: red,
              size: 75,
            ),

            const SizedBox(height: 20),

            const Text(
              'ВХОД АДМИНИСТРАТОРА',
              style: TextStyle(
                color: red,
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 25),

            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                hintText: 'Электронная почта',
                filled: true,
              ),
            ),

            const SizedBox(height: 15),

            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                hintText: 'Пароль',
                filled: true,
              ),
            ),

            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: () {
                print('НАЖАЛИ ВОЙТИ');
                print('ПОЧТА: ${emailController.text}');

                adminLogin(
                  emailController.text,
                  passwordController.text,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: red,
                foregroundColor: Colors.white,
              ),
              child: const Text('ВОЙТИ'),
            ),

            const SizedBox(height: 10),

            TextButton(
              onPressed: () {
                setState(() {
                  showAdminLogin = false;
                });
              },
              child: const Text(
                'НАЗАД',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> createLicense(int durationDays) async {
  setState(() {
    creatingLicense = true;
    createdLicenseKey = null;
  });

  try {
    final response = await Supabase.instance.client.rpc(
      'create_license',
      params: {
        'p_duration_days': durationDays,
      },
    );

    if (!mounted) return;

    setState(() {
      createdLicenseKey = response.toString();
    });
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ошибка создания ключа: $e'),
      ),
    );
  } finally {
    if (mounted) {
      setState(() {
        creatingLicense = false;
      });
    }
  }
}

Future<void> showLicenseList() async {
  try {
    final response = await Supabase.instance.client.rpc(
      'get_license_list_full',
    );

    if (!mounted) return;

    final licenses = List<Map<String, dynamic>>.from(response);

    String formatDate(dynamic value) {
      if (value == null) return 'Не указана';

      final date = DateTime.tryParse(value.toString());
      if (date == null) return 'Не указана';

      return '${date.day.toString().padLeft(2, '0')}.'
          '${date.month.toString().padLeft(2, '0')}.'
          '${date.year}';
    }

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: dark,
          title: const Text(
            'СПИСОК КЛЮЧЕЙ',
            style: TextStyle(color: red),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: licenses.isEmpty
                ? const Text(
                    'Ключей пока нет',
                    style: TextStyle(color: Colors.white),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: licenses.length,
                    itemBuilder: (context, index) {
                      final license = licenses[index];

                      final key = license['key_value']?.toString();

                      final revoked = license['revoked_at'] != null;
                      final activated =
                          license['activated_at'] != null;

                      final expiresAt = license['expires_at'] == null
                          ? null
                          : DateTime.tryParse(
                              license['expires_at'].toString(),
                            );

                      final expired = activated &&
                          expiresAt != null &&
                          DateTime.now().isAfter(expiresAt);

                      final status = revoked
                          ? 'ОТКЛЮЧЁН'
                          : expired
                              ? 'ИСТЁК'
                              : activated
                                  ? 'АКТИВЕН'
                                  : 'НЕ АКТИВИРОВАН';

                      return Card(
                        color: const Color(0xFF252525),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              SelectableText(
                                key ?? 'Старый ключ — недоступен',
                                style: const TextStyle(
                                  color: red,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              if (key != null)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () {
                                      Clipboard.setData(
                                        ClipboardData(text: key),
                                      );

                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text('Ключ скопирован!'),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.copy),
                                    label: const Text('КОПИРОВАТЬ'),
                                  ),
                                ),

                              Text(
                                'Срок: ${license['duration_days']} дней',


style: const TextStyle(
                                  color: Colors.white,
                                ),
                              ),

                              Text(
                                'Создан: ${formatDate(license['created_at'])}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                ),
                              ),

                              Text(
                                'Активирован: ${formatDate(license['activated_at'])}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                ),
                              ),

                              Text(
                                'Истекает: ${formatDate(license['expires_at'])}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                ),
                              ),

                              Text(
                                'Статус: $status',
                                style: TextStyle(
                                  color: revoked || expired
                                      ? Colors.red
                                      : activated
                                          ? Colors.green
                                          : Colors.orange,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              if (!revoked && !expired)
                                TextButton(
                                  onPressed: () async {
                                    try {
                                      await Supabase.instance.client.rpc(
                                        'revoke_license_by_id',
                                        params: {
                                          'p_license_id':
                                              license['license_id'],
                                        },
                                      );

                                      if (!dialogContext.mounted) return;

                                      Navigator.pop(dialogContext);
                                      showLicenseList();
                                    } catch (e) {
                                      if (!dialogContext.mounted) return;

                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Не удалось отключить ключ',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  child: const Text(
                                    'ОТКЛЮЧИТЬ КЛЮЧ',
                                    style: TextStyle(color: red),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'ЗАКРЫТЬ',
                style: TextStyle(color: red),
              ),
            ),
          ],
        );
      },
    );
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ошибка загрузки ключей: $e'),
      ),
    );
  }
}

Widget adminPanelScreen() {
  return Scaffold(
    backgroundColor: dark,
    appBar: AppBar(
      backgroundColor: dark,
      title: const Text(
        'ПАНЕЛЬ АДМИНИСТРАТОРА',
        style: TextStyle(color: red),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.logout, color: Colors.white),
          onPressed: () async {
            await Supabase.instance.client.auth.signOut();
            if (!mounted) return;
            setState(() {
              adminLoggedIn = false;
              showAdminLogin = false;
            });
          },
        ),
      ],
    ),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text(
              'СОЗДАТЬ КЛЮЧ ДОСТУПА',
              style: TextStyle(
                color: red,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
           const SizedBox(height: 25),

SizedBox(
  width: double.infinity,
  child: ElevatedButton(
    onPressed: showLicenseList,
    style: ElevatedButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      padding: const EdgeInsets.all(16),
    ),
    child: const Text('СПИСОК КЛЮЧЕЙ'),
  ),
),

const SizedBox(height: 20),

for (final days in [1, 7, 15, 30])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: creatingLicense
                        ? null
                        : () => createLicense(days),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(16),
                    ),
                    child: Text('СОЗДАТЬ КЛЮЧ НА $days ДНЕЙ'),
                  ),
                ),
              ),

            if (creatingLicense)
              const CircularProgressIndicator(),

            if (createdLicenseKey != null) ...[
              const SizedBox(height: 25),
              const Text(
                'НОВЫЙ КЛЮЧ:',
                style: TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 10),
              SelectableText(
                createdLicenseKey!,
                style: const TextStyle(
                  color: red,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(text: createdLicenseKey!),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Ключ скопирован!'),
                    ),
                  );
                },
                icon: const Icon(Icons.copy),
                label: const Text('КОПИРОВАТЬ КЛЮЧ'),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

Widget licenseScreen() {
  return Scaffold(
    backgroundColor: dark,
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock, color: red, size: 75),
            const SizedBox(height: 20),
            const Text(
              'FIX SENSITIVITY',
              style: TextStyle(
                color: red,
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            const Text('ВВЕДИ КЛЮЧ ДОСТУПА'),
            const SizedBox(height: 25),
            TextField(
              controller: licenseController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'FIX-XXXX-XXXX-XXXX',
                filled: true,
                fillColor: panel,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 15),
            if (licenseMessage.isNotEmpty)
              Text(
                licenseMessage,
                style: const TextStyle(color: red),
              ),
            const SizedBox(height: 15),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: checkingLicense
                    ? null
                    : () => activateKey(licenseController.text),
                style: ElevatedButton.styleFrom(
                  backgroundColor: red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(17),
                ),
                child: checkingLicense
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('АКТИВИРОВАТЬ КЛЮЧ'),
             ),
            ),

            const SizedBox(height: 15),

            TextButton(
              onPressed: () {
                setState(() {
                  showAdminLogin = true;
                });
              },
              child: const Text(
                'ВХОД АДМИНИСТРАТОРА',
                style: TextStyle(color: Colors.white),
             ),
            ),

          ],
        ),
      ),
    ),
  );
}
Widget settingsScreen() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'НАСТРОЙКИ',
          style: TextStyle(
            color: red,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Подбери значения под себя',
          style: TextStyle(color: Colors.white60),
        ),
        const SizedBox(height: 18),
        sliderCard('Камера', camera, (v) {
          setState(() => camera = v);
        }),
        sliderCard('Прицел', scope, (v) {
          setState(() => scope = v);
        }),
        sliderCard('Стрельба', shooting, (v) {
          setState(() => shooting = v);
        }),
        sliderCard('Гироскоп', gyro, (v) {
          setState(() => gyro = v);
        }),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: saveSettings,
          icon: const Icon(Icons.save),
          label: const Text('СОХРАНИТЬ НАСТРОЙКИ'),
          style: ElevatedButton.styleFrom(
            backgroundColor: red,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.all(17),
          ),
        ),
        OutlinedButton(
          onPressed: resetSettings,
          style: OutlinedButton.styleFrom(
            foregroundColor: red,
          ),
          child: const Text('СБРОСИТЬ НАСТРОЙКИ'),
        ),
      ],
    );
  }

  Widget profilesScreen() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'МОИ ПРОФИЛИ',
          style: TextStyle(
            color: red,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: createProfile,
          icon: const Icon(Icons.add),
          label: const Text('СОЗДАТЬ ПРОФИЛЬ'),
          style: ElevatedButton.styleFrom(
            backgroundColor: red,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.all(16),
          ),
        ),
        const SizedBox(height: 12),
        if (profiles.isEmpty)
          const Card(
            color: panel,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Пока нет профилей. Создай первый!',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ...profiles.asMap().entries.map((entry) {
          final index = entry.key;
          final profile = entry.value;

          return Card(
            color: panel,
            child: ListTile(
              leading: const Icon(Icons.person, color: red, size: 30),
              title: Text(
                profile['name'].toString(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                'Камера ${profile['camera'].round()} • '
                'Прицел ${profile['scope'].round()}',
              ),
              onTap: () => selectProfile(profile),
              trailing: IconButton(
                icon: const Icon(Icons.delete, color: red),
                onPressed: () => deleteProfile(index),
              ),
            ),
          );
        })
      ],
    );
  }

  @override
  Widget build(BuildContext
context) {
    if (!loaded) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
if (showAdminLogin) {
  return adminLoginScreen();
}
if (adminLoggedIn) {
  return adminPanelScreen();
}

if (!licenseValid) {
  return licenseScreen();
}
    final screens = [
      homeScreen(),
      settingsScreen(),
      profilesScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'FIX SENSITIVITY',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: dark,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: screens[page],
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF191919),
        indicatorColor: red.withValues(alpha: 0.2),
        selectedIndex: page,
        onDestinationSelected: (index) {
          setState(() => page = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: red),
            label: 'Главная',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune),
            selectedIcon: Icon(Icons.tune, color: red),
            label: 'Настройки',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: red),
            label: 'Профили',
          ),
        ],
      ),
    );
}

  @override
  void dispose() {
    licenseController.dispose();
    super.dispose();
  }
}


