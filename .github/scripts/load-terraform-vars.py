import json
import os
import re
import secrets
import sys


VARIABLE_NAME = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
WORKFLOW_RESERVED_VARIABLES = {"aws_region", "environment"}


def parse_object(name):
    raw = os.environ.get(name, "{}")
    try:
        value = json.loads(raw)
    except json.JSONDecodeError as error:
        raise ValueError(f"{name} must contain a valid JSON object") from error
    if not isinstance(value, dict):
        raise ValueError(f"{name} must contain a JSON object")
    return value


def terraform_value(value):
    if isinstance(value, str):
        return value
    if value is None:
        return "null"
    return json.dumps(value, separators=(",", ":"), ensure_ascii=False)


def mask_secret(value):
    if isinstance(value, str) and value:
        escaped = value.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
        print(f"::add-mask::{escaped}")
    elif isinstance(value, dict):
        for nested_value in value.values():
            mask_secret(nested_value)
    elif isinstance(value, list):
        for nested_value in value:
            mask_secret(nested_value)


def append_github_env(name, value, env_file):
    if "\0" in value:
        raise ValueError(f"{name} cannot contain a NUL character")
    delimiter = f"gha_{secrets.token_hex(16)}"
    while delimiter in value:
        delimiter = f"gha_{secrets.token_hex(16)}"
    with open(env_file, "a", encoding="utf-8") as output:
        output.write(f"{name}<<{delimiter}\n")
        output.write(value)
        if not value.endswith("\n"):
            output.write("\n")
        output.write(f"{delimiter}\n")


def main():
    variables = parse_object("TF_VARS_JSON")
    sensitive_variables = parse_object("TF_SECRETS_JSON")

    duplicates = variables.keys() & sensitive_variables.keys()
    if duplicates:
        raise ValueError(f"Terraform variables must not appear in both JSON objects: {', '.join(sorted(duplicates))}")

    all_variables = {**variables, **sensitive_variables}
    for name in all_variables:
        if not VARIABLE_NAME.fullmatch(name):
            raise ValueError(f"Invalid Terraform variable name: {name!r}")
        if name in WORKFLOW_RESERVED_VARIABLES:
            raise ValueError(f"{name!r} is set by the workflow and must not be in the JSON objects")

    env_file = os.environ.get("GITHUB_ENV")
    if not env_file:
        raise ValueError("GITHUB_ENV is not set")

    for value in sensitive_variables.values():
        mask_secret(value)

    for name, value in all_variables.items():
        append_github_env(f"TF_VAR_{name}", terraform_value(value), env_file)

    print(f"Loaded {len(variables)} Terraform variables and {len(sensitive_variables)} secret variables.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as error:
        print(f"::error::{error}", file=sys.stderr)
        sys.exit(1)
