#!/usr/bin/env python3
"""
MashDeck Linux - Setup Script
"""

from setuptools import setup, find_packages
from pathlib import Path

here = Path(__file__).parent
readme = (here / "README.md").read_text() if (here / "README.md").exists() else ""

setup(
    name="mashdeck",
    version="0.2.0",
    description="Map gamepad inputs to keyboard shortcuts and system actions",
    long_description=readme,
    long_description_content_type="text/markdown",
    author="Innoiso Technology",
    license="MIT",
    classifiers=[
        "Development Status :: 4 - Beta",
        "Environment :: X11 Applications :: GTK",
        "Intended Audience :: End Users/Desktop",
        "License :: OSI Approved :: MIT License",
        "Operating System :: POSIX :: Linux",
        "Programming Language :: Python :: 3",
        "Programming Language :: Python :: 3.9",
        "Programming Language :: Python :: 3.10",
        "Programming Language :: Python :: 3.11",
        "Programming Language :: Python :: 3.12",
        "Topic :: Desktop Environment",
        "Topic :: Games/Entertainment",
    ],
    keywords="gamepad controller keyboard mapper desktop automation",
    package_dir={"": "src"},
    packages=find_packages(where="src"),
    py_modules=[
        "main",
        "models",
        "config_store",
        "keycode_resolver",
        "keyboard_injector",
        "gamepad_input",
        "window_manager",
        "controller_mapper",
        "tray_icon",
        "config_window",
        "radial_menu_window",
    ],
    python_requires=">=3.9",
    install_requires=[
        "evdev>=1.6.0",
        "PyGObject>=3.42",
        "pystray>=0.19",
        "Pillow>=9.0",
    ],
    extras_require={
        "uinput": ["python-uinput>=0.11"],
    },
    entry_points={
        "console_scripts": [
            "mashdeck=main:main",
        ],
    },
    data_files=[
        ("share/applications", ["mashdeck.desktop"]),
        ("share/mashdeck", ["../assets/icon/mashdeck-1024.png"]),
    ],
    project_urls={
        "Source": "https://github.com/innoiso/mashdeck",
    },
)
