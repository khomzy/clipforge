import 'package:flutter/material.dart';
import 'package:clipforge/features/projects/presentation/new_project_dialog.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 900;

        if (desktop) {
          return const _DesktopHome();
        }

        return const _MobileHome();
      },
    );
  }
}

// ============================================================
// MOBILE HOME
// ============================================================

class _MobileHome extends StatelessWidget {
  const _MobileHome();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
              sliver: SliverList(
                delegate: SliverChildListDelegate(
                  [
                    const _MobileHeader(),

                    const SizedBox(height: 24),

                    const Text(
                      'Continue Creating',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 14),

                    const _FeaturedProject(),

                    const SizedBox(height: 14),

                    const Row(
                      children: [
                        Expanded(
                          child: _MiniProjectCard(
                            title: 'Tokyo Night Drive',
                            duration: '00:59',
                            status: 'Healthy',
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: _MiniProjectCard(
                            title: 'Surf Session Bali',
                            duration: '01:37',
                            status: 'Synced',
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    const _NewProjectButton(),

                    const SizedBox(height: 28),

                    const _SectionHeader(
                      title: 'Trending Templates',
                    ),

                    const SizedBox(height: 14),

                    SizedBox(
                      height: 150,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: const [
                          _TemplateCard(
                            title: 'Cinematic Film',
                            subtitle: '15.2K uses',
                            icon: Icons.movie_creation_outlined,
                          ),
                          _TemplateCard(
                            title: 'Travel Journal',
                            subtitle: '11.8K uses',
                            icon: Icons.flight_takeoff,
                          ),
                          _TemplateCard(
                            title: 'Glitch Energy',
                            subtitle: '9.4K uses',
                            icon: Icons.bolt,
                          ),
                          _TemplateCard(
                            title: 'Minimal Memories',
                            subtitle: '6.7K uses',
                            icon: Icons.auto_awesome,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),

      bottomNavigationBar: const _MobileNavigation(),
    );
  }
}

class _MobileHeader extends StatelessWidget {
  const _MobileHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const _ClipForgeLogo(),
        const SizedBox(width: 10),
        const Text(
          'ClipForge',
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
        ),
        const Spacer(),
        IconButton(
          onPressed: () {},
          icon: const Icon(Icons.notifications_none_rounded),
        ),
        const CircleAvatar(
          radius: 18,
          backgroundColor: Color(0xFF172235),
          child: Icon(
            Icons.person_outline,
            size: 20,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// DESKTOP HOME
// ============================================================

class _DesktopHome extends StatelessWidget {
  const _DesktopHome();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          const _DesktopSidebar(),

          Expanded(
            child: Column(
              children: [
                const _DesktopTopBar(),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(32),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 1500,
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Welcome back',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 15,
                            ),
                          ),

                          SizedBox(height: 5),

                          Text(
                            'Continue creating',
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                            ),
                          ),

                          SizedBox(height: 26),

                          _DesktopFeaturedProject(),

                          SizedBox(height: 34),

                          _DesktopSectionHeader(
                            title: 'Your Projects',
                          ),

                          SizedBox(height: 16),

                          _DesktopProjectsGrid(),

                          SizedBox(height: 38),

                          _DesktopSectionHeader(
                            title: 'Trending Templates',
                          ),

                          SizedBox(height: 16),

                          _DesktopTemplates(),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// DESKTOP SIDEBAR
// ============================================================

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 230,
      decoration: const BoxDecoration(
        color: Color(0xFF070C13),
        border: Border(
          right: BorderSide(
            color: Color(0xFF17202D),
          ),
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 20,
          ),
          child: Column(
            children: [
              const Row(
                children: [
                  _ClipForgeLogo(),
                  SizedBox(width: 10),
                  Text(
                    'ClipForge',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 36),

              const _SidebarItem(
                icon: Icons.home_rounded,
                title: 'Home',
                selected: true,
              ),

              const _SidebarItem(
                icon: Icons.folder_outlined,
                title: 'Projects',
              ),

              const _SidebarItem(
                icon: Icons.dashboard_customize_outlined,
                title: 'Templates',
              ),

              const _SidebarItem(
                icon: Icons.cloud_outlined,
                title: 'Cloud',
              ),

              const Spacer(),

              const _SidebarItem(
                icon: Icons.settings_outlined,
                title: 'Settings',
              ),

              const SizedBox(height: 10),

              const Divider(),

              const SizedBox(height: 10),

              Row(
                children: [
                  const CircleAvatar(
                    radius: 18,
                    backgroundColor: Color(0xFF162133),
                    child: Icon(
                      Icons.person_outline,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ClipForge User',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'All projects synced',
                          style: TextStyle(
                            color: Colors.blue.shade300,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool selected;

  const _SidebarItem({
    required this.icon,
    required this.title,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: selected
            ? const Color(0xFF102442)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        dense: true,
        leading: Icon(
          icon,
          color: selected
              ? const Color(0xFF2584FF)
              : Colors.white60,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: selected
                ? Colors.white
                : Colors.white70,
            fontWeight:
                selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        onTap: () {},
      ),
    );
  }
}

// ============================================================
// DESKTOP TOP BAR
// ============================================================

class _DesktopTopBar extends StatelessWidget {
  const _DesktopTopBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(
        color: Color(0xFF070C13),
        border: Border(
          bottom: BorderSide(
            color: Color(0xFF17202D),
          ),
        ),
      ),
      child: Row(
        children: [
          const Expanded(
            child: SizedBox(
              width: 420,
              child: TextField(
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search projects and templates',
                  filled: true,
                  fillColor: Color(0xFF101722),
                  border: OutlineInputBorder(
                    borderSide: BorderSide.none,
                    borderRadius: BorderRadius.all(
                      Radius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(width: 24),

          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_none_rounded),
          ),

          const SizedBox(width: 8),

          FilledButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.add),
            label: const Text('New Project'),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// FEATURED PROJECT
// ============================================================

class _FeaturedProject extends StatelessWidget {
  const _FeaturedProject();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF152A48),
            Color(0xFF080E17),
          ],
        ),
        border: Border.all(
          color: const Color(0xFF176FFF),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Continue Editing',
              style: TextStyle(
                color: Color(0xFF4B9BFF),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),

            const Spacer(),

            const Text(
              'Mountain Escape',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 4),

            const Text(
              'Last edited 2h ago • 01:24 / 03:18',
              style: TextStyle(
                color: Colors.white60,
              ),
            ),

            const SizedBox(height: 15),

            Row(
              children: [
                FilledButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Jump Back In'),
                ),

                const Spacer(),

                const _StatusPill(
                  text: 'Healthy',
                  icon: Icons.check_circle,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopFeaturedProject extends StatelessWidget {
  const _DesktopFeaturedProject();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 290,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [
            Color(0xFF13233D),
            Color(0xFF080D15),
          ],
        ),
        border: Border.all(
          color: const Color(0xFF17345E),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CONTINUE EDITING',
                    style: TextStyle(
                      color: Color(0xFF428DFF),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                      fontSize: 12,
                    ),
                  ),

                  const Spacer(),

                  const Text(
                    'Cinematic Travel Vlog',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    '4K • 30fps • Autosaved',
                    style: TextStyle(
                      color: Colors.white54,
                    ),
                  ),

                  const SizedBox(height: 20),

                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: () {},
                        icon: const Icon(
                          Icons.play_arrow_rounded,
                        ),
                        label: const Text('Resume Editing'),
                      ),

                      const SizedBox(width: 12),

                      const _StatusPill(
                        text: 'Project Healthy',
                        icon: Icons.check_circle,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(width: 40),

            Expanded(
              flex: 6,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF101722),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Icon(
                    Icons.movie_creation_outlined,
                    size: 74,
                    color: Color(0xFF2584FF),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// PROJECT CARDS
// ============================================================

class _MiniProjectCard extends StatelessWidget {
  final String title;
  final String duration;
  final String status;

  const _MiniProjectCard({
    required this.title,
    required this.duration,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 170,
      decoration: BoxDecoration(
        color: const Color(0xFF0D141F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF1B2737),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF172133),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Center(
                  child: Icon(
                    Icons.play_circle_outline,
                    size: 38,
                    color: Colors.white70,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 5),

            Text(
              '$duration • $status',
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// NEW PROJECT
// ============================================================

class _NewProjectButton extends StatelessWidget {
  const _NewProjectButton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 66,
      child: FilledButton(
        onPressed: () {
          showDialog(
            context: context,
            builder: (context) => const NewProjectDialog(),
          );
        },
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_circle_outline,
              size: 27,
            ),
            SizedBox(width: 12),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'New Project',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                Text(
                  'Start from scratch',
                  style: TextStyle(
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// TEMPLATES
// ============================================================

class _TemplateCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;

  const _TemplateCard({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 135,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0C131D),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xFF1A2634),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Center(
                child: Icon(
                  icon,
                  size: 38,
                  color: const Color(0xFF478FFF),
                ),
              ),
            ),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(
                color: Colors.white38,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// DESKTOP PROJECTS
// ============================================================

class _DesktopProjectsGrid extends StatelessWidget {
  const _DesktopProjectsGrid();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: const [
        Expanded(
          child: _DesktopProjectCard(
            title: 'Tokyo Night Drive',
            subtitle: 'Edited 1h ago',
            status: 'Healthy',
          ),
        ),
        SizedBox(width: 16),
        Expanded(
          child: _DesktopProjectCard(
            title: 'Surf Session Bali',
            subtitle: 'Edited yesterday',
            status: 'Synced',
          ),
        ),
        SizedBox(width: 16),
        Expanded(
          child: _DesktopProjectCard(
            title: 'Neon Portraits',
            subtitle: 'Edited 4 days ago',
            status: 'Needs Attention',
          ),
        ),
      ],
    );
  }
}

class _DesktopProjectCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String status;

  const _DesktopProjectCard({
    required this.title,
    required this.subtitle,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 210,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0B121C),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF192536),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF131E2D),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Center(
                child: Icon(
                  Icons.play_circle_outline_rounded,
                  size: 48,
                  color: Colors.white60,
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 3),

          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.white38,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            status,
            style: const TextStyle(
              color: Color(0xFF4A96FF),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// DESKTOP TEMPLATES
// ============================================================

class _DesktopTemplates extends StatelessWidget {
  const _DesktopTemplates();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: const [
        Expanded(
          child: _TemplateCard(
            title: 'Cinematic Film',
            subtitle: '15.2K uses',
            icon: Icons.movie,
          ),
        ),
        SizedBox(width: 16),
        Expanded(
          child: _TemplateCard(
            title: 'Travel Vibes',
            subtitle: '11.8K uses',
            icon: Icons.flight,
          ),
        ),
        SizedBox(width: 16),
        Expanded(
          child: _TemplateCard(
            title: 'Rhythm Cut',
            subtitle: '9.4K uses',
            icon: Icons.graphic_eq,
          ),
        ),
        SizedBox(width: 16),
        Expanded(
          child: _TemplateCard(
            title: 'Retro Reel',
            subtitle: '8.7K uses',
            icon: Icons.camera_roll_outlined,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// COMMON COMPONENTS
// ============================================================

class _ClipForgeLogo extends StatelessWidget {
  const _ClipForgeLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 35,
      height: 35,
      decoration: BoxDecoration(
        color: const Color(0xFF147BFF),
        borderRadius: BorderRadius.circular(9),
      ),
      child: const Icon(
        Icons.movie_filter_outlined,
        color: Colors.white,
        size: 21,
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String text;
  final IconData icon;

  const _StatusPill({
    required this.text,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1B28),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: Colors.greenAccent,
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const Spacer(),
        TextButton(
          onPressed: () {},
          child: const Text('View all'),
        ),
      ],
    );
  }
}

class _DesktopSectionHeader extends StatelessWidget {
  final String title;

  const _DesktopSectionHeader({
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w700,
          ),
        ),
        const Spacer(),
        TextButton(
          onPressed: () {},
          child: const Text('View all'),
        ),
      ],
    );
  }
}

// ============================================================
// MOBILE NAVIGATION
// ============================================================

class _MobileNavigation extends StatelessWidget {
  const _MobileNavigation();

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: 0,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.folder_outlined),
          label: 'Projects',
        ),
        NavigationDestination(
          icon: Icon(Icons.add_circle_outline),
          label: 'Create',
        ),
        NavigationDestination(
          icon: Icon(Icons.grid_view_outlined),
          label: 'Templates',
        ),
        NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          label: 'Settings',
        ),
      ],
    );
  }
}