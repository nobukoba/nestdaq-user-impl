"""Select one RCNP unicast address. Never fall back to wildcard bind."""
import ipaddress
import socket
import sys

host,port=sys.argv[1:]
if host=='localhost': host='127.0.0.1'
try:
    ipaddress.IPv4Address(host)
except ValueError:
    addresses=sorted({row[4][0] for row in socket.getaddrinfo(host,None,socket.AF_INET,socket.SOCK_STREAM)})
    if len(addresses)!=1:
        sys.exit(f"Specify the dedicated IPv4 address explicitly. Candidates: {addresses}")
    host=addresses[0]
ip=ipaddress.IPv4Address(host)
if (ip.is_loopback and host!="127.0.0.1") or ip.is_unspecified or ip.is_multicast or ip.is_reserved or int(ip)<2**24:
    sys.exit("Specify the RCNP node's dedicated unicast IPv4 address")
if not port.isascii() or not port.isdigit() or len(port)>5 or port.startswith('0') or not 1<=int(port)<=65535 or port in ('8084','18084'):
    sys.exit("Specify a valid TCP port distinct from the monitor")
print(f"tcp://{ip}:{port}")
