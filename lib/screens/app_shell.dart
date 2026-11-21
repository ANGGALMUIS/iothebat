import 'package:flutter/material.dart';
import '../widgets/common.dart';
import 'atur_screen.dart';
import 'pasien_screen.dart';
import 'riwayat_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: IndexedStack(
          index: _index,
          children: const [PasienScreen(), RiwayatScreen(), AturScreen()],
        ),
        bottomNavigationBar: NavBar(index: _index, onTap: (i) => setState(() => _index = i)),
      );
}
