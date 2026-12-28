import 'package:material_ui/material_ui.dart';

class MiniPingaDivider extends StatelessWidget {
  final String name;
  const MiniPingaDivider({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      child: Padding(
        padding: const EdgeInsets.all(2.0),
        child: SizedBox(
          width: 100,
          height: 100,
          child: Stack(
            children: [
              Positioned.fill(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    name,
                    style: Theme.of(context).textTheme.titleSmall!.copyWith(
                      color: Colors.grey,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              Positioned.fill(
                child: Align(
                  alignment: Alignment.bottomRight,
                  child: Icon(Icons.arrow_right, size: 32, color: Colors.grey),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
