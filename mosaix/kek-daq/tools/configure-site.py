"""Set site addresses in a fresh deployment, never in a Git checkout."""
import ipaddress, re, sys
from pathlib import Path
root=Path(__file__).resolve().parents[1]
if not (root/'src/nestdaq-user-impl/CMakeLists.txt').exists() or (root/'run/current-daq').exists():
    sys.exit('Run in a fresh deployment before DAQ initialization.')
values={}
for old,label in [('daq-host.example.org','DAQ FQDN'),('daq-host','DAQ host'),('receiver-host','RCNP host')]:
    val=input(label+' > ').strip()
    if not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9.-]*',val):sys.exit('Invalid hostname')
    values[old]=val
for old,label in [('192.0.2.10','DAQ monitor'),('198.51.100.20','RCNP NAT'),('198.51.100.21','RCNP receiver'),('203.0.113.10','DAQ sensor interface'),('203.0.113.11','TLU')]:
    values[old]=str(ipaddress.IPv4Address(input(label+' IPv4 > ').strip()))
pattern=re.compile('|'.join(map(re.escape,values)))
for path in [*root.glob('*.sh'),*root.glob('*.py'),*root.glob('rcnp/*.*'),*root.glob('configs/*/*.sh'),*root.glob('manuals/*.md'),*root.glob('docs/*.md')]:
    if path.is_file() and path.suffix in ('.md','.sh','.py'):
        content=path.read_text()
        new=pattern.sub(lambda m:values[m[0]],content)
        if new!=content:path.write_text(new)
