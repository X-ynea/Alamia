"""Importe les sons de l'autrice (mp3) vers assets/audio (ogg).

Usage : python3 tools/import_sons.py <dossier des mp3>
Coupe, enlève les silences, boucle sans couture les ambiances et met chaque
son à un pic de -1 dB. Le volume dans le jeu se règle ensuite dans data/sons.json.
"""
import json, re, subprocess, sys, os

SRC = sys.argv[1]
OUT = 'assets/audio'

def dur(path):
    return float(subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries', 'format=duration',
                                          '-of', 'csv=p=0', path]).decode())

def peak(path):
    err = subprocess.run(['ffmpeg', '-hide_banner', '-i', path, '-af', 'volumedetect', '-f', 'null', '-'],
                         capture_output=True, text=True).stderr
    return float(re.search(r'max_volume: (-?[\d.]+)', err).group(1))

def run(args):
    subprocess.run(['ffmpeg', '-y', '-hide_banner', '-loglevel', 'error'] + args, check=True)

TRIM_START = 'silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.02'
TRIM_END = 'areverse,' + TRIM_START + ',areverse'

def oneshot(src, dst, start=None, end=None, trim=True, fade=0.03, pre=''):
    """Un son court : coupé, silences retirés, petits fondus, pic à -1 dB."""
    tmp = dst + '.tmp.wav'
    f = []
    if start is not None or end is not None:
        f.append('atrim=%s' % ':'.join(x for x in [
            'start=%g' % start if start is not None else '', 'end=%g' % end if end is not None else ''] if x))
        f.append('asetpts=PTS-STARTPTS')
    if trim:
        f += [TRIM_START, TRIM_END]
    if pre:
        f.append(pre)
    f.append('aresample=44100')
    run(['-i', os.path.join(SRC, src), '-af', ','.join(f), tmp])
    d = dur(tmp)
    gain = -1.0 - peak(tmp)
    run(['-i', tmp, '-af', 'afade=t=in:d=%g,afade=t=out:st=%g:d=%g,volume=%.2fdB' % (fade, max(0, d - fade * 3), fade * 3, gain),
         '-c:a', 'libvorbis', '-q:a', '5', dst])
    os.remove(tmp)

def loop(src, dst, xfade=1.5, start=None, end=None):
    """Une ambiance : la fin se fond dans le début, pour tourner en boucle sans couture."""
    tmp = dst + '.tmp.wav'
    trim = ''
    if start is not None or end is not None:
        trim = 'atrim=start=%g%s,asetpts=PTS-STARTPTS,' % (start or 0, ':end=%g' % end if end else '')
    run(['-i', os.path.join(SRC, src), '-af', trim + 'aresample=44100', tmp])
    L = dur(tmp)
    tmp2 = dst + '.tmp2.wav'
    run(['-i', tmp, '-i', tmp, '-filter_complex',
         '[0]atrim=start=%g,asetpts=PTS-STARTPTS[body];'
         '[1]atrim=end=%g,asetpts=PTS-STARTPTS[head];[body][head]acrossfade=d=%g:c1=tri:c2=tri' % (xfade, xfade, xfade),
         tmp2])
    gain = -1.0 - peak(tmp2)
    run(['-i', tmp2, '-af', 'volume=%.2fdB' % gain, '-c:a', 'libvorbis', '-q:a', '5', dst])
    os.remove(tmp); os.remove(tmp2)

R = OUT + '/rivage'; T = OUT + '/tav'; RES = OUT + '/reserve'
for d in (R, T, RES):
    os.makedirs(d, exist_ok=True)

# Banquise
for i in (1, 2, 3):
    oneshot('multiple ice breaks %d.mp3' % i, '%s/glace_craque_%d.ogg' % (R, i), fade=0.05)
oneshot('ice break fall.mp3', R + '/glace_cede.ogg', 0.45, 3.6)
oneshot('Plouf.mp3', R + '/plouf.ogg')
# Rongeur : 7 petits cris découpés
cuts = [(0, 0.5), (0.6, 0.69), (0.8, 0.965), (1.05, 1.295), (1.39, 1.595), (1.69, 1.93), (2.03, 2.23)]
for i, (a, b) in enumerate(cuts, 1):
    oneshot('Rat squeaking.mp3', '%s/rongeur_%d.ogg' % (R, i), a, b, fade=0.01)
# Cimetière d'épaves
loop('Snowball roll.mp3', R + '/boule_roule.ogg', xfade=0.4)
oneshot('snowball explode.mp3', R + '/boule_eclate.ogg')
oneshot('Claw attack 1.mp3', R + '/griffes_1.ogg')
oneshot('Claw attack 2.mp3', R + '/griffes_2.ogg')
oneshot('ice block preparing.mp3', R + '/griffes_prepare.ogg')
oneshot('boat creak 1.mp3', R + '/bois_craque_1.ogg', fade=0.1)
oneshot('boat creak 2.mp3', R + '/bois_craque_2.ogg', fade=0.1)
# Récif du Nœud
loop('Crab swimming.mp3', R + '/crabe_eau.ogg', xfade=2.0)
oneshot('Crab sound.mp3', R + '/crabe_rugit.ogg', 0.25, 14.0, fade=0.1)
# Village, échos, cloches
oneshot('Echoes.mp3', R + '/echo_statue.ogg', 0, 2.6, fade=0.1)
oneshot('Bells freezes.mp3', R + '/givre_retombe.ogg', 0, 1.7, fade=0.08)
oneshot('Child call.mp3', R + '/enfant_appel.ogg', 0.15, 1.05, fade=0.03,
        pre='apad=pad_dur=0.6,aloop=loop=1:size=2147483647')
# Flash d'Ilo : trois couches (village en boucle, vagues en boucle, mouettes de temps en temps)
loop('village ambiance.mp3', R + '/flash_village.ogg', xfade=2.0)
loop('sea waves.mp3', R + '/flash_vagues.ogg', xfade=3.0)
oneshot('seagulls.mp3', R + '/flash_mouettes.ogg', fade=0.3)
oneshot('children singing.mp3', R + '/comptine.ogg', fade=0.5)
# Tav
oneshot('tav grunt.mp3', T + '/cri_echec.ogg', fade=0.01)
for i in (1, 2, 3):
    oneshot('tav humming %d.mp3' % i, '%s/fredonne_%d.ogg' % (T, i), fade=0.4)
oneshot('tav evil laugh.mp3', T + '/rire_malefique.ogg', fade=0.1)
oneshot('tav evil laugh echoing.mp3', T + '/rire_malefique_echo.ogg', fade=0.2)
oneshot('tav laughing.mp3', T + '/rire.ogg', fade=0.1)
oneshot('tav scream.mp3', T + '/cri_peur.ogg', 0, 2.5, fade=0.1)
oneshot('tav siren song.mp3', T + '/chant_sirene.ogg', fade=0.8)
# Réserve
loop('Creepy ambiance.mp3', RES + '/ambiance_inquietante.ogg', xfade=2.0)
oneshot('little girl laugh.mp3', RES + '/rire_fillette.ogg', fade=0.05)
print('ok')
