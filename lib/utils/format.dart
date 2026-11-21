String two(int n) => n.toString().padLeft(2, '0');

String fmtTime(DateTime t) => '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';

String fmtHm(DateTime t) => '${two(t.hour)}:${two(t.minute)}';

String fmtDm(DateTime t) => '${two(t.day)}/${two(t.month)}';
