#!/usr/bin/env python3
"""Provision only the isolated Glaw owner Worker, with no credential files."""
import getpass
import hashlib
import json
import pathlib
import secrets
import subprocess

HERE = pathlib.Path(__file__).resolve().parent
CONFIG = "wrangler.owner.toml"

def main():
    username = input("Glaw owner username: ").strip()
    password = getpass.getpass("Owner password from your password manager (24+ characters): ")
    confirmation = getpass.getpass("Repeat owner password: ")
    if not username or len(username)>256 or not 24<=len(password)<=256 or password!=confirmation:
        raise SystemExit("Invalid username or password confirmation.")
    salt = secrets.token_bytes(16)
    verifier = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt, 100000).hex()
    payload = {"OWNER_USERNAME": username, "OWNER_PASSWORD_HASH": verifier, "OWNER_PASSWORD_SALT": salt.hex()}
    del password, confirmation
    subprocess.run(["wrangler", "deploy", "--config", CONFIG], cwd=HERE, check=True)
    subprocess.run(["wrangler", "secret", "bulk", "--config", CONFIG], cwd=HERE, input=json.dumps(payload), text=True, check=True)
    print("Owner verifier configured. Test the HTTPS endpoint before enabling the Premium workflow.")

if __name__ == "__main__":
    main()
