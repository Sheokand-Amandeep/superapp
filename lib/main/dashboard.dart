import 'package:material_ui/material_ui.dart';
import 'controls.dart';

class Dashboard extends StatelessWidget {
  final ValueChanged<String>? onOpenMiniApp;

  const Dashboard({super.key, this.onOpenMiniApp});

  Widget _buildAppCard(
    BuildContext context, {
    required String title,
    required String description,
    required IconData icon,
    required Color color,
    required String appId,
  }) {
    final theme = Theme.of(context);

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onOpenMiniApp?.call(appId),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SuperApp Hub'),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Settings',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const Controls()),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildAppCard(
            context,
            title: 'Bigg Boss 20',
            description: 'Episode link finder and direct download manager',
            icon: Icons.tv,
            color: Colors.amber,
            appId: 'biggboss',
          ),
          _buildAppCard(
            context,
            title: 'Tasks Cadence',
            description: 'Interval-based habit & recurring tasks tracker',
            icon: Icons.check_circle_outline,
            color: Colors.green,
            appId: 'tasks',
          ),
          _buildAppCard(
            context,
            title: 'Budget • CRED Pay',
            description: 'Direct UPI payments via CRED app',
            icon: Icons.credit_card,
            color: Colors.tealAccent,
            appId: 'budget',
          ),
        ],
      ),
    );
  }
}
