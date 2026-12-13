"""Exercise the shipped launcher with isolated downloads and no browser access."""
import json
import subprocess
import tempfile
import threading
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[1]


class ReelTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(tmp.cleanup)
        cls.home = Path(tmp.name).resolve()
        launcher = (ROOT / 'Reel.command').read_text()
        source = launcher.split("python3 - <<'PY'\n", 1)[1].rsplit('\nPY', 1)[0]
        compile(source, 'Reel.command', 'exec')
        cls.app = {}
        with patch.object(Path, 'home', return_value=cls.home):
            exec(source.split('with http.server.ThreadingHTTPServer', 1)[0], cls.app)

    def test_javascript(self):
        script = self.app['page'].split('<script>')[1].split('</script>')[0]
        subprocess.run(['node', '--check'], input=script, text=True, check=True)

    def test_single_video(self):
        normalize = self.app['normalize']
        self.assertEqual(normalize('https://youtube.com/watch?v=abc&list=xyz'),
                         'https://www.youtube.com/watch?v=abc')
        for url in ['file:///tmp/test', 'https://user@example.org', 'not a URL']:
            with self.assertRaises(ValueError):
                normalize(url)

    def test_vimeo(self):
        request = self.app['video_request']
        url, args = request('https://vimeo.com/123/abc', '')
        self.assertEqual(url, 'https://player.vimeo.com/video/123?h=abc')
        self.assertNotIn('--cookies-from-browser', args)
        for url in ['https://vimeo.com.example.org/123', 'http://vimeo.com/123',
                    'https://www.youtube.com/123']:
            with self.assertRaises(ValueError):
                request(url, 'chrome')

    def test_http_download(self):
        app = self.app
        fixture = self.home / 'clip.mp4'
        fixture.write_bytes(b'fixture' * 4096)
        info = self.home / 'clip.json'
        info.write_text(json.dumps(dict(id='local', title='Test clip', extractor='generic',
            extractor_key='Generic', webpage_url='https://example.org/test',
            url=fixture.as_uri(), ext='mp4', height=360, vcodec='avc1', acodec='mp4a')))
        options = app['base'] + ['--enable-file-urls', '--load-info-json', str(info)]
        server = app['http'].server.ThreadingHTTPServer(('127.0.0.1', 0), app['Handler'])
        with server, patch.dict(app, base=options, address='127.0.0.1:%d' % server.server_port):
            threading.Thread(target=server.serve_forever, daemon=True).start()
            try:
                root = 'http://' + app['address'] + '/'
                with urlopen(root, timeout=10) as response:
                    self.assertIn(app['token'], response.read().decode())
                data = json.dumps(dict(url='https://example.org/test', quality='720')).encode()
                with self.assertRaises(HTTPError) as error:
                    urlopen(root + 'save', data, timeout=10)
                self.assertEqual(error.exception.code, 403)
                error.exception.close()
                for path in ['info', 'save']:
                    req = Request(root + path, data, {'X-Reel': app['token']})
                    with urlopen(req, timeout=60) as response:
                        events = [json.loads(line) for line in response]
                    self.assertEqual(events[-1], {'done': True}, events)
                    if path == 'info':
                        self.assertEqual(events[0]['title'], 'Test clip')
                    else:
                        self.assertTrue(any('progress' in event for event in events))
                        saved = app['folder'] / events[-2]['saved']
                        self.assertEqual(saved.read_bytes(), fixture.read_bytes())
            finally:
                server.shutdown()

    def test_package(self):
        names = ['Reel.command', 'README.md', 'LICENSE']
        archive = self.home / 'Reel.zip'
        subprocess.run(['git', 'archive', '--format=zip', '--prefix=Reel/',
                        '-o', str(archive), 'HEAD', '--', *names], cwd=ROOT, check=True)
        with zipfile.ZipFile(archive) as z:
            self.assertEqual(set(z.namelist()), {'Reel/'} | {'Reel/' + n for n in names})
            for name in names:
                self.assertEqual(z.read('Reel/' + name), (ROOT / name).read_bytes())
            self.assertTrue(z.getinfo('Reel/Reel.command').external_attr >> 16 & 0o111)


if __name__ == '__main__':
    unittest.main()
