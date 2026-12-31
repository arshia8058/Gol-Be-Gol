import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../data/store.dart';
import 'pickers.dart';
import 'player_page.dart';
import 'team_page.dart';
import 'widgets.dart';

/// Local profile: name, avatar color, favorite team/player. Device-only,
/// clearly labeled — there is no account or sign-in.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final _nameController = TextEditingController();

  static const _colors = [
    0xFF00E65C,
    0xFF00B4D8,
    0xFF7C4DFF,
    0xFFFF3B47,
    0xFFFFC531,
    0xFFFF7A1A,
    0xFFEC407A,
    0xFF26A69A,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _nameController.text = context.app.profileName;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.profile)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const ProfileAvatar(size: 84),
                  const SizedBox(height: 12),
                  Text(
                    app.profileName.trim().isEmpty
                        ? s.localProfile
                        : app.profileName.trim(),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.localProfileNote,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: context.muted),
                  ),
                ],
              ),
            ),
          ),
          SectionTitle(title: s.yourName),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameController,
                      decoration: InputDecoration(hintText: s.yourName),
                      onSubmitted: (v) => app.setProfile(name: v.trim()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: () =>
                        app.setProfile(name: _nameController.text.trim()),
                    child: Text(s.save),
                  ),
                ],
              ),
            ),
          ),
          SectionTitle(title: s.avatarColor),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final color in _colors)
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => app.setProfile(color: color),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Color(color),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: app.profileColor == color
                                ? context.accentText
                                : context.border,
                            width: app.profileColor == color ? 3 : 1,
                          ),
                        ),
                        child: app.profileColor == color
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
          SectionTitle(title: s.favoriteTeam),
          Card(
            child: ListTile(
              leading: app.profileFavTeam == null
                  ? Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: context.greenSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.shield_outlined,
                        color: context.accentText,
                      ),
                    )
                  : TeamAvatar(team: app.profileFavTeam!, fa: app.fa),
              title: Text(
                app.profileFavTeam?.display(app.fa) ?? s.notSet,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (app.profileFavTeam != null)
                    IconButton(
                      icon: const Icon(Icons.open_in_new_rounded, size: 19),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => TeamPage(team: app.profileFavTeam!),
                        ),
                      ),
                    ),
                  Icon(Icons.edit_outlined, color: context.muted),
                ],
              ),
              onTap: () async {
                final picked = await pickTeam(context);
                if (picked != null) await app.setProfile(favTeam: picked);
              },
            ),
          ),
          SectionTitle(title: s.favoritePlayer),
          Card(
            child: ListTile(
              leading: app.profileFavPlayer == null
                  ? Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: context.greenSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.person_outline_rounded,
                        color: context.accentText,
                      ),
                    )
                  : PlayerAvatar(
                      name: app.profileFavPlayer!.display(app.fa),
                      image: app.profileFavPlayer!.image,
                    ),
              title: Text(
                app.profileFavPlayer?.display(app.fa) ?? s.notSet,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: app.profileFavPlayer?.teamDisplay(app.fa) == null
                  ? null
                  : Text(app.profileFavPlayer!.teamDisplay(app.fa)!),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (app.profileFavPlayer != null)
                    IconButton(
                      icon: const Icon(Icons.open_in_new_rounded, size: 19),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              PlayerPage(player: app.profileFavPlayer!),
                        ),
                      ),
                    ),
                  Icon(Icons.edit_outlined, color: context.muted),
                ],
              ),
              onTap: () async {
                final picked = await pickPlayer(context);
                if (picked != null) await app.setProfile(favPlayer: picked);
              },
            ),
          ),
        ],
      ),
    );
  }
}
