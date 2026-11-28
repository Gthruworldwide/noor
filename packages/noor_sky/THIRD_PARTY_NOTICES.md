# Third-party notices

## IAU constellation boundary data

Files generated into `lib/src/data/`:

- `iau_bounds_data.dart`
- `iau_names_data.dart`

Source: Olaf Frohn, **d3-celestial**,
`data/constellations.bounds.json` and `data/constellations.json`,
https://github.com/ofrohn/d3-celestial (fetched over HTTPS on 2026-11-27).
The boundary file digitises the 88 IAU constellation boundaries; the names file
supplies the Latin and Arabic labels used for display.

License (BSD 3-Clause), verbatim:

> Copyright (c) 2015, Olaf Frohn
> All rights reserved.
>
> Redistribution and use in source and binary forms, with or without
> modification, are permitted provided that the following conditions are met:
>
> 1. Redistributions of source code must retain the above copyright notice,
>    this list of conditions and the following disclaimer.
> 2. Redistributions in binary form must reproduce the above copyright notice,
>    this list of conditions and the following disclaimer in the documentation
>    and/or other materials provided with the distribution.
> 3. Neither the name of the copyright holder nor the names of its contributors
>    may be used to endorse or promote products derived from this software
>    without specific prior written permission.
>
> THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
> AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
> IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
> ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
> LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
> CONSEQUENTIAL DAMAGES (HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER
> IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
> ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
> POSSIBILITY OF SUCH DAMAGE.

The data is used only to name IAU constellations. It carries no astrological
meaning and is never used for personality, prediction or advice.

## `astronomia`

`astronomia 1.1.1` is a runtime dependency under the MIT License,
Copyright (c) 2026 Daniel Vilela. Its public `lib/<module>.dart` exports are
the only API used here.
