# SynoCommunity package Home Assistant Core

!!! danger "Home Assistant Core is not supported as an installation method"
    ***Home Assistant Core*** will not be supported as installation method from Home Assistant version 2025.12.

    See [Deprecating Core and Supervised installation methods, and 32-bit systems](https://www.home-assistant.io/blog/2025/05/22/deprecating-core-and-supervised-installation-methods-and-32-bit-systems/)
    We still provide packages for 64-bit archs beyond this version, as long as it still works.

    **For Home Assistant on Synology devices, the use of container deployment is recommended.**

!!! warning "Limitations"
    ***Home Assistant Core*** is a python application and does not contain all Homeassistant features
    - Addons are not supported
    - The restart of home assistant within the web UI is not supported anymore. You have to use the DSM Package Center (or shell command) to restart HA
    - Integrated updates are not supported (except for HACS components)
    - When enabling integrations, please consider that dependent modules that are cross-compiled must either be installed with the package or available in the index (i.e. on pypi.com)
    - The package installation (and update) takes a lot of time (see section below)

## Package Installation and Update
!!! warning "Installation takes a long time"
    This is a huge package and installation may take some time and display an error. <br>
    In this case please press abort and do not retry installation. <br>
    The package installer will display "Installing..." and finally "Running". <br>
    For systems with low resources it may take up to 60 minutes until the web frontend is running and does not display "Home Assistant is starting..." anymore. <br>
    _This is caused by installation of cross-compiled modules included in the package and by modules required for the core system that are downloaded and installed from the internet._

## Available Integrations

When enabling integrations, only pure-python modules or cross-compiled modules installed with the package will work.

Many integrations require additional native Python 3 modules that have to be
available as (cross-) compiled wheels for the respective DSM architecture.

Here is an example of an error message visible in logs (accessible from webui or
on the system at `/var/packages/homeassistant/var/homeassistant.log`) when
module has to be built for architecture and requires a package upgrade to do
so:

```
2018-12-09 01:42:26 ERROR (Thread-10) [homeassistant.util.package]
Unable to install package homekit==0.10: Failed building wheel for gmpy2
Failed building wheel for py25519
```

Please submit a
[request for additonal integration](https://github.com/SynoCommunity/spksrc/issues/new)
you are interested in and add the label `request/homeassistant-integration`. We will do our best to get it available in next version update.

The section "State of the Default Integrations" reports integrations that are known to work (or fail) and their availability.
Some are supported only on DiskStation models with x86_64 CPU architecture.
This list is outdated and not maintained anymore.

## Manually editing the Configuration

Some Components are fully configurable in the Home Assistant Frontend, but others are based on manual settings in the configuration file.

To access the configuration file, you need to enable SSH service (Control Panel → Terminal & SNMP → Enable SSH service) to gain access to your system.
You need a file editor like the default installed `vi` or `vim`. The installation of `nano` is recommended for beginners (contained in [SynoCli File Tools](synocli-file.md)).

Then use the following command to edit the configuration according to
[application documentation](https://home-assistant.io/getting-started/configuration/)

```
sudo nano /var/packages/homeassistant/var/config/configuration.yaml
```

When restarting the service after configuration changes, please check the service log in the webui (or in `/var/packages/homeassistant/var/homeassistant.log`).

## Manually adding python modules

To manually add python modules for integrations you need ssh access to your system.

If such modules (and their dependencies) are pure python, you will succeed to install with:

`/var/packages/homeassistant/target/env/bin/pip install {module}=={version}`

Such manually installed modules can be added to a custom requirements file to get re-installed on package updates (since 2022.10.5-19).

For that add your custom modules to the file:

`/var/packages/homeassistant/var/requirements-custom.txt`

You have to run the pip command to manually install modules as user `sc-homeassistant`. So it might be easier to add the modules to `requirements-custom.txt` and manually install homeassistant again (using the downloaded spk file).

The manual installation of python modules is also usefull while development of HA package updates.
_**Detailed instructions:**_

```
sudo -i

su sc-homeassistant -s /bin/bash

cd /var/packages/homeassistant/target/env

# use any pip command like:

./bin/pip install --no-deps spotifyaio==2.0.2

./bin/pip freeze > requirements.txt

./bin/pip install pipdeptree

./bin/pipdeptree

# finally restart homeassistant in the package center
```

## Troubleshooting

As homeassistant has such a lot of dependent python packages, there are still incompatible packages after installation.

When an integration fails to install within homeassistant, this can often be solved by restarting homeassistant: since Homeassistant Core 2022.10.5 the restart in homeassistant does not work anymore. You have to stop/run in the DSM package center (or `synopkg restart homeassistant` in the shell on an ssh session).


## Related discussions

- How to give access to usb device [#4651](https://github.com/SynoCommunity/spksrc/issues/4651#issuecomment-850561562)

## State of Home Assistant Package Versions

- **2023.7.3-22**  Depends on Python 3.11 <br>
  WARNING: only aarch64 and x64 archs are used to validate working integrations in the list below. <br>
  Packages are provided for x64 (x86_64), evansport (i686) and aarch64 (arm64). <br>
  armv7 and qoriq models are not supported anymore (deactivated per 2025/02/22).

- **2024.12.5-24** requires DSM >= 7.1 and supports models with x64, aarch64 and i686 (evansport) architectures. <br>
  Depends on Python 3.12 <br>
  _originally planned to provide version 2025.1.4, but this version has a breaking issue (it supports encrypted backups only and those are not decryptable except by restore)._
  
  (There was a list of supported integrations updated up to v2024.12.5.)

- **2025.11.3-25** requires DSM >= 7.2 and supports models with x64 and aarch64 architectures. <br>
  Depends on Python 3.13 <br>
  This is the last release of Home Assistant Core that is officially supported. <br>
  All integrations that can be configured with an UI are supported.

- **2026.7.4-26** requires DSM >= 7.2 and supports models with x64 and aarch64 architectures. <br>
  Depends on Python 3.14 <br>
  Despite versions after 2025.12.x are not officially supported anymore, it still works and you can ignore the "Unsupported installation method" warning. <br>
  All integrations that can be configured with an UI are supported.

- **2026.9.4-27** requires DSM >= 7.2 and supports models with x64 and aarch64 architectures. <br>
  Depends on Python 3.14 <br>
  Despite versions after 2025.12.x are not officially supported anymore, it still works and you can ignore the "Unsupported installation method" warning. <br>
  All integrations that can be configured with an UI are supported.

- **2026.12.2-28** requires DSM >= 7.2 and supports models with x64 and aarch64 architectures. <br>
  Depends on Python 3.14 <br>
  **This is a critical security update; therefore, we did not wait for the final 2026.12 version.**
  Despite versions after 2025.12.x are not officially supported anymore, it still works and you can ignore the "Unsupported installation method" warning. <br>
  All integrations that can be configured with an UI are supported, except 'Keyboard Remote'. 

