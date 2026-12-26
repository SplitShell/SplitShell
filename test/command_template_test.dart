import 'package:flutter_test/flutter_test.dart';

import 'package:splitshell/models/command.models.dart';
import 'package:splitshell/services/command_template.services.dart';

void main()
{
	test('trova i parametri in ordine, senza doppioni', ()
	{
		expect(CommandTemplate.paramNames('git checkout {{branch}} && git pull origin {{ branch }}'), ['branch']);
		expect(CommandTemplate.paramNames('scp {{file}} {{user}}@{{host}}:{{dest}}'), ['file', 'user', 'host', 'dest']);
		expect(CommandTemplate.paramNames('echo {nessuno} {{con spazio}}'), isEmpty);
	});

	test('sostituisce i valori', ()
	{
		final result = CommandTemplate.render('ssh {{user}}@{{ host }} -p {{port}}', {'user': 'root', 'host': 'srv'});
		expect(result, 'ssh root@srv -p {{port}}');
	});

	test('sincronizza i parametri mantenendo le impostazioni', ()
	{
		const existing = [
			CommandParam(name: 'branch', defaultValue: 'main', choices: ['main', 'dev']),
			CommandParam(name: 'vecchio'),
		];
		final params = CommandTemplate.syncParams('git push {{remote}} {{branch}}', existing);
		expect(params.map((p) => p.name), ['remote', 'branch']);
		expect(params[1].defaultValue, 'main');
		expect(params[1].choices, ['main', 'dev']);
	});

	test('righe da eseguire', ()
	{
		expect(CommandTemplate.lines('cd progetto\r\nflutter pub get\n\n'), ['cd progetto', 'flutter pub get']);
	});
}
