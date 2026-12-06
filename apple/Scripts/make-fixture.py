#!/usr/bin/env python3
"""Build the frozen native fixture without decoding the whole guide into memory."""
import argparse
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


class GuideReader:
    def __init__(self, stream):
        self.stream = stream
        self.buffer = ''
        self.decoder = json.JSONDecoder()

    def fill(self):
        chunk = self.stream.read(65536)
        self.buffer += chunk
        return bool(chunk)

    def peek(self):
        self.buffer = self.buffer.lstrip()
        while not self.buffer and self.fill():
            self.buffer = self.buffer.lstrip()
        return self.buffer[:1]

    def expect(self, character):
        if self.peek() != character:
            raise ValueError(f'Expected {character!r} in guide')
        self.buffer = self.buffer[1:]

    def value(self):
        self.peek()
        # Read beyond a bare number at a chunk boundary before committing it.
        while True:
            try:
                value, end = self.decoder.raw_decode(self.buffer)
            except json.JSONDecodeError:
                if not self.fill() or len(self.buffer) > 1024 * 1024:
                    raise
            else:
                if end == len(self.buffer) and self.fill():
                    continue
                self.buffer = self.buffer[end:]
                return value

    def entries(self, start, end):
        self.expect(start)
        if self.peek() != end:
            while True:
                yield
                if self.peek() != ',':
                    break
                self.expect(',')
        self.expect(end)

    def records(self):
        for _ in self.entries('{', '}'):
            key = self.value()
            self.expect(':')
            if key in {'channels', 'programmes'}:
                for _ in self.entries('[', ']'):
                    yield key, self.value()
            else:
                yield key, self.value()
        if self.peek():
            raise ValueError('Unexpected data after guide')


def write_fixture(db, guide_path, playlist):
    db.executescript("""
        CREATE TABLE metadata (key TEXT PRIMARY KEY, value INTEGER NOT NULL);
        CREATE TABLE channel (
          ordinal INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE, title TEXT NOT NULL,
          category TEXT NOT NULL, guide_id TEXT, logo_url TEXT
        );
        CREATE TABLE channel_stream (
          channel_id TEXT NOT NULL REFERENCES channel(id), priority INTEGER NOT NULL,
          url TEXT NOT NULL, PRIMARY KEY (channel_id, priority)
        ) WITHOUT ROWID;
        CREATE TABLE programme (
          source TEXT NOT NULL, channel TEXT NOT NULL, start INTEGER NOT NULL,
          end INTEGER NOT NULL, title TEXT NOT NULL, summary TEXT NOT NULL,
          PRIMARY KEY (source, channel, start), CHECK(end > start)
        ) WITHOUT ROWID;
    """)
    listings, channels, snapshot = [], [], None
    statement = 'INSERT OR IGNORE INTO programme VALUES (?, ?, ?, ?, ?, ?)'
    with guide_path.open(encoding='utf-8') as file:
        for key, item in GuideReader(file).records():
            if key == 'channels':
                if not isinstance(item['id'], str) or not item['id']:
                    raise ValueError('Invalid guide channel identity')
                channels.append({'id': item['id']})
            elif key == 'programmes':
                start, end = item['start'], item['end']
                if not (isinstance(start, int) and isinstance(end, int) and end > start
                        and isinstance(item['title'], str) and item['title'].strip()):
                    raise ValueError('Invalid programme')
                listings.append(('freeview', item['stationId'], start // 1000, end // 1000,
                                 item['title'], item.get('description', '')))
                if len(listings) == 512:
                    db.executemany(statement, listings)
                    listings.clear()
            elif key == 'fetchedAt':
                snapshot = item // 1000
        db.executemany(statement, listings)

    grouped = json.loads(subprocess.run(
        ['node', str(ROOT / 'apple/Scripts/channels.mjs'), str(playlist)],
        input=json.dumps(channels), text=True, capture_output=True, check=True
    ).stdout)
    db.executemany('INSERT INTO channel VALUES (?, ?, ?, ?, ?, ?)', (
        (i, row['id'], row['title'], row['category'], row['guideId'], row['logoURL'])
        for i, row in enumerate(grouped)
    ))
    db.executemany('INSERT INTO channel_stream VALUES (?, ?, ?)', (
        (row['id'], priority, url) for row in grouped
        for priority, url in enumerate(row['streams'])
    ))
    programmes = db.execute('SELECT count(*) FROM programme').fetchone()[0]
    coverage = sum(bool(row['guideId']) for row in grouped)
    if not (snapshot and programmes and coverage):
        raise ValueError('Fixture is missing guide coverage or a snapshot date')
    db.execute("INSERT INTO metadata VALUES ('snapshot', ?)", (snapshot,))
    print(f'{len(grouped)} channels, {coverage} matched, {programmes} programmes')


def write_stress_fixture(db, count):
    db.executescript("""
        DELETE FROM programme;
        DELETE FROM channel_stream;
        DELETE FROM channel;
        UPDATE metadata SET value = 1796472000 WHERE key = 'snapshot';
    """)
    db.executemany('INSERT INTO channel VALUES (?, ?, ?, ?, ?, ?)', (
        (index, f'fixture-{index}', f'UK channel {index + 1}', 'General', str(index), None)
        for index in range(500)
    ))
    db.executemany('INSERT INTO programme VALUES (?, ?, ?, ?, ?, ?)', (
        ('freeview', str(index), 1796428800 + slot * 1800,
         1796428800 + (slot + 1) * 1800, f'Programme {slot + 1}', '')
        for index in range(500) for slot in range(count // 500)
    ))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--guide', type=Path, default=ROOT / 'public/epg/tv.json')
    parser.add_argument('--playlist', type=Path, default=ROOT / 'public/tv/default.m3u')
    parser.add_argument('--output', type=Path, default=ROOT / 'apple/Fixture/UK.sqlite')
    parser.add_argument('--stress', type=int, choices=[50000, 100000])
    args = parser.parse_args()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=args.output.parent) as directory:
        staging = Path(directory) / 'guide.sqlite'
        db = sqlite3.connect(staging)
        try:
            with db:
                write_fixture(db, args.guide, args.playlist)
                if args.stress:
                    write_stress_fixture(db, args.stress)
            if db.execute('PRAGMA quick_check').fetchone() != ('ok',):
                raise ValueError('Invalid SQLite fixture')
        finally:
            db.close()
        os.replace(staging, args.output)


if __name__ == '__main__':
    main()
