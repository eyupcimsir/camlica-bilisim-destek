# flutter-build.yml dosyasindan yalniz Windows x64 derleyen camlica-build.yml uretir.
# RustDesk guncellenince depo kokunden calistir: python camlica/akis-uret.py
import re
s = open('.github/workflows/flutter-build.yml', encoding='utf-8').read()
bas, jobs = s.split('\njobs:\n', 1)
bas = bas.replace('name: Build the flutter version of the RustDesk', 'name: Camlica Bilisim Destek (Windows)', 1)
assert 'on:\n  workflow_call:\n' in bas
bas = bas.replace('on:\n  workflow_call:\n', 'on:\n  workflow_dispatch:\n', 1)
bas = bas.replace('        default: "nightly"', '        default: "camlica"', 1)
bas = bas.replace('  workflow_dispatch:\n    inputs:\n',
                  '  workflow_dispatch:\n    inputs:\n'
                  '      anahtarsiz-deneme:\n'
                  '        description: "Anahtarsiz deneme (yalniz derlenir mi diye, surum yuklenmez)"\n'
                  '        type: boolean\n'
                  '        default: false\n', 1)
assert 'anahtarsiz-deneme' in bas
bas += '\npermissions:\n  contents: write\n'
parcalar = re.split(r'(?m)^(?=  [A-Za-z0-9_-]+:\n)', jobs)
tut = ['validate-update-metadata-keys', 'generate-bridge', 'build-RustDeskTempTopMostWindow', 'build-for-windows-flutter']
secilen = [p for p in parcalar if p.strip() and p.split(':', 1)[0].strip() in tut]
assert len(secilen) == 4, [p.split(':', 1)[0] for p in secilen]
govde = ''.join(secilen)
govde, n1 = re.subn(r'          - \{\n              target: windows-11-arm,\n              platform: ARM64,\n            \}\n', '', govde)
govde, n2 = re.subn(r'          - \{\n              target: aarch64-pc-windows-msvc,.*?\n            \}\n', '', govde, flags=re.S)
assert n1 == 1 and n2 == 1, (n1, n2)
kontrol = '''      - name: Camlica anahtar kontrolu
        if: ${{ !inputs.anahtarsiz-deneme }}
        shell: bash
        run: |
          if grep -q 'ANAHTAR_BEKLENIYOR' src/camlica.rs; then
            echo "src/camlica.rs icinde ACIK_ANAHTAR doldurulmamis"; exit 1
          fi

'''
eski = '''      - name: Checkout source code
        uses: actions/checkout@34e114876b0b11c390a56381ad16ebd13914f8d5 # v4
        with:
          submodules: recursive

'''
i = govde.index('  build-for-windows-flutter:')
j = govde.index(eski, i) + len(eski)
govde = govde[:j] + kontrol + govde[j:]
ust = '# Camlica: flutter-build.yml dosyasindan yalniz Windows x64 icin uretildi.\n# Yeniden uretmek icin: python camlica/akis-uret.py\n'
open('.github/workflows/camlica-build.yml', 'w', encoding='utf-8', newline='\n').write(ust + bas + '\njobs:\n' + govde)
print('tamam')
